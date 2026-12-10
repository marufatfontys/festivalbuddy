const express = require('express');
const session = require('express-session');
const argon2 = require('argon2');
const nodemailer = require('nodemailer');
const { simpleParser } = require('mailparser');
const cors = require('cors');
const multer = require('multer');
const path = require('path');
const fs = require('fs');
const crypto = require('node:crypto');
const { randomUUID, randomBytes, randomInt, createHash, timingSafeEqual } = crypto;
const { encrypt, decrypt } = require('./encryption');
const { PRIVACY_HTML, VISITOR_TERMS_HTML, ORGANIZER_TERMS_HTML } = require('./legal_pages');

// Load .env file automatically if present locally
const envPaths = [path.join(__dirname, '..', '.env'), path.join(__dirname, '.env')];
for (const envPath of envPaths) {
  if (fs.existsSync(envPath)) {
    const lines = fs.readFileSync(envPath, 'utf8').split(/\r?\n/);
    for (const line of lines) {
      const trimmed = line.trim();
      if (trimmed && !trimmed.startsWith('#') && trimmed.includes('=')) {
        const idx = trimmed.indexOf('=');
        const key = trimmed.substring(0, idx).trim();
        const val = trimmed.substring(idx + 1).trim();
        if (!process.env[key]) {
          process.env[key] = val;
        }
      }
    }
  }
}

const app = express();
const PORT = process.env.PORT || 3000;

app.disable('x-powered-by');
app.set('trust proxy', 1);

const sessionCookieOptions = {
  httpOnly: true,
  sameSite: 'lax',
  secure: process.env.NODE_ENV === 'production',
  path: '/',
};

// Middleware
app.use(cors({ origin: true, credentials: true }));
app.use(express.json({ limit: '10mb' }));
app.use(session({
  name: 'fb.sid',
  secret: process.env.SESSION_SECRET || randomBytes(32).toString('hex'),
  resave: false,
  saveUninitialized: false,
  cookie: {
    ...sessionCookieOptions,
    maxAge: 15 * 60 * 1000,
  },
}));
app.use('/api/auth', (req, res, next) => {
  res.set('Cache-Control', 'no-store');
  next();
});

// Self-hosted Postfix / SMTP Mailer (defaults to local Postfix on 127.0.0.1:25)
const EMAIL_FROM =
  process.env.EMAIL_FROM || 'Festival Buddy <noreply@festivalbuddy.live>';
const EMAIL_REPLY_TO =
  process.env.EMAIL_REPLY_TO || 'support@festivalbuddy.live';
const mailTransporter = nodemailer.createTransport({
  host: process.env.SMTP_HOST || '127.0.0.1',
  port: Number(process.env.SMTP_PORT || 25),
  secure: process.env.SMTP_SECURE === 'true',
  ...(process.env.SMTP_USER && process.env.SMTP_PASS
    ? {
        auth: {
          user: process.env.SMTP_USER,
          pass: process.env.SMTP_PASS,
        },
      }
    : {}),
  tls: { rejectUnauthorized: false },
});

async function sendAuthCodeEmail({ to, code, purpose }) {
  const isReset = purpose === 'password_reset';
  const subject = isReset
    ? 'Reset Your Festival Buddy Password'
    : 'Your Festival Buddy Verification Code';
  const heading = isReset
    ? 'Password Reset Request'
    : 'Verify Your Email Address';
  const lead = isReset
    ? 'We received a request to reset your Festival Buddy password. Enter this 6-digit code in the app or web portal:'
    : 'Use this 6-digit verification code to confirm your Festival Buddy email address:';

  const text = `${heading}\n\n${lead}\n\n${code}\n\nThis code expires in 10 minutes.\nIf you did not request this, you can safely ignore this email.\n`;
  const html = `
    <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif; max-width: 520px; margin: 0 auto; padding: 24px; background: #0f172a; color: #f8fafc; border-radius: 14px;">
      <h2 style="margin: 0 0 12px; color: #fbbf24; font-size: 20px;">${heading}</h2>
      <p style="margin: 0 0 20px; color: #cbd5e1; font-size: 14px; line-height: 1.55;">${lead}</p>
      <div style="background: #1e293b; border: 1px solid #475569; border-radius: 10px; padding: 16px; text-align: center; margin-bottom: 20px;">
        <span style="font-size: 32px; font-weight: 800; letter-spacing: 8px; color: #ffffff;">${code}</span>
      </div>
      <p style="margin: 0; color: #94a3b8; font-size: 12px; line-height: 1.5;">
        This code expires in 10 minutes and can only be used once.<br/>
        If you did not request this, you can safely ignore this message.
      </p>
    </div>
  `.trim();

  await mailTransporter.sendMail({
    from: EMAIL_FROM,
    replyTo: EMAIL_REPLY_TO,
    to,
    subject,
    text,
    html,
  });
}

// Log incoming requests
app.use((req, res, next) => {
  console.log(`[${new Date().toLocaleTimeString()}] ${req.method} ${req.url}`);
  next();
});

// Configure Multer with Memory Storage (works on Vercel Serverless & locally)
const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 5 * 1024 * 1024 }
});

// Serve legacy local uploads if running locally
const uploadsDir = path.join(__dirname, 'uploads');
if (!process.env.VERCEL && fs.existsSync(uploadsDir)) {
  app.use('/uploads', express.static(uploadsDir));
}

// Serve the built Flutter Web Admin Panel static files from ../public
const publicWebDir = path.join(__dirname, '..', 'public');
if (fs.existsSync(publicWebDir)) {
  const mainDartJsPath = path.join(publicWebDir, 'main.dart.js');
  const webBuildHash = fs.existsSync(mainDartJsPath)
    ? createHash('sha256')
        .update(fs.readFileSync(mainDartJsPath))
        .digest('hex')
        .slice(0, 12)
    : String(Date.now());

  function setNoStoreHeaders(res) {
    res.setHeader(
      'Cache-Control',
      'no-store, no-cache, must-revalidate, proxy-revalidate'
    );
    res.setHeader('CDN-Cache-Control', 'no-store');
    res.setHeader('Pragma', 'no-cache');
    res.setHeader('Expires', '0');
  }

  app.get(['/', '/index.html'], (req, res, next) => {
    const indexPath = path.join(publicWebDir, 'index.html');
    if (!fs.existsSync(indexPath)) return next();
    setNoStoreHeaders(res);
    res.type('text/html; charset=utf-8');
    const html = fs
      .readFileSync(indexPath, 'utf8')
      .replace(
        'src="flutter_bootstrap.js"',
        `src="flutter_bootstrap.js?v=${webBuildHash}"`
      );
    return res.send(html);
  });

  app.get('/flutter_bootstrap.js', (req, res, next) => {
    const bootstrapPath = path.join(publicWebDir, 'flutter_bootstrap.js');
    if (!fs.existsSync(bootstrapPath)) return next();
    setNoStoreHeaders(res);
    res.type('application/javascript; charset=utf-8');
    const js = fs
      .readFileSync(bootstrapPath, 'utf8')
      .replace(
        '"mainJsPath":"main.dart.js"',
        `"mainJsPath":"main.dart.js?v=${webBuildHash}"`
      )
      .replace(
        '_flutter.loader.load({',
        `_flutter.loader.load({\n  config: { assetBase: "/v/${webBuildHash}/" },`
      );
    return res.send(js);
  });

  app.get('/.well-known/apple-app-site-association', (req, res) => {
    res.setHeader('Content-Type', 'application/json');
    res.setHeader('Cache-Control', 'public, max-age=3600');
    return res.json({
      webcredentials: {
        apps: ['8CAZG9N2PF.com.maruf.festivalbuddy'],
      },
    });
  });

  app.get(
    ['/assets/FontManifest.json', '/v/:buildHash/assets/FontManifest.json'],
    (req, res, next) => {
      const manifestPath = path.join(publicWebDir, 'assets', 'FontManifest.json');
      if (!fs.existsSync(manifestPath)) return next();
      setNoStoreHeaders(res);
      res.type('application/json; charset=utf-8');
      const manifest = fs
        .readFileSync(manifestPath, 'utf8')
        .replace(
          '"fonts/MaterialIcons-Regular.otf"',
          `"fonts/MaterialIcons-Regular.otf?v=${webBuildHash}"`
        );
      return res.send(manifest);
    }
  );

  const publicStaticMiddleware = express.static(publicWebDir, {
    maxAge: '7d',
    setHeaders: (res, filePath) => {
      if (filePath.endsWith('index.html') ||
          filePath.endsWith('flutter_bootstrap.js') ||
          filePath.endsWith('flutter_service_worker.js') ||
          filePath.endsWith('main.dart.js') ||
          filePath.endsWith('FontManifest.json') ||
          filePath.endsWith('MaterialIcons-Regular.otf') ||
          filePath.endsWith('version.json')) {
        setNoStoreHeaders(res);
      } else {
        res.setHeader('Cache-Control', 'public, max-age=604800');
      }
    },
  });

  app.use('/v/:buildHash', publicStaticMiddleware);
  app.use(publicStaticMiddleware);
}

// ============================================================================
// UNIFIED SQLITE ADAPTER (Turso Cloud libSQL on Vercel OR Local SQLite3 on Mac)
// ============================================================================
let libsqlClient = null;
let localSqliteDb = null;
let dbInitialized = false;
let dbInitPromise = null;

function initDatabaseDriver() {
  if (process.env.TURSO_DATABASE_URL) {
    const { createClient } = require('@libsql/client');
    libsqlClient = createClient({
      url: process.env.TURSO_DATABASE_URL,
      authToken: process.env.TURSO_AUTH_TOKEN,
    });
    console.log('🌐 Connected to Turso Cloud SQLite:', process.env.TURSO_DATABASE_URL);
  } else {
    try {
      const { createClient } = require('@libsql/client');
      const dbPath = path.join(__dirname, 'festivalbuddy.db');
      libsqlClient = createClient({
        url: `file:${dbPath}`,
      });
      console.log('💾 Connected to Local SQLite via @libsql/client at', dbPath);
    } catch (_) {
      const sqlite3 = require('sqlite3').verbose();
      const dbPath = path.join(__dirname, 'festivalbuddy.db');
      localSqliteDb = new sqlite3.Database(dbPath);
      console.log('💾 Connected to Local SQLite via sqlite3 at', dbPath);
    }
  }
}

initDatabaseDriver();

async function dbAll(sql, args = []) {
  if (libsqlClient) {
    const rs = await libsqlClient.execute({ sql, args });
    return rs.rows;
  }
  return new Promise((resolve, reject) => {
    localSqliteDb.all(sql, args, (err, rows) => {
      if (err) reject(err);
      else resolve(rows || []);
    });
  });
}

async function dbGet(sql, args = []) {
  const rows = await dbAll(sql, args);
  return rows[0] || null;
}

async function dbRun(sql, args = []) {
  if (libsqlClient) {
    const rs = await libsqlClient.execute({ sql, args });
    return { changes: rs.rowsAffected || 0 };
  }
  return new Promise((resolve, reject) => {
    localSqliteDb.run(sql, args, function (err) {
      if (err) reject(err);
      else resolve({ changes: this.changes || 0 });
    });
  });
}

// ============================================================================
// 5 DEDICATED DATABASES / TABLES:
// 1. visitor_accounts           (Auto-approved visitor accounts)
// 2. organizer_accounts         (Approved organizer accounts)
// 3. pending_organizer_accounts (Pending organizer applications awaiting admin approval)
// 4. published_events           (Approved public festivals)
// 5. pending_event_approvals    (Pending organizer events awaiting admin approval)
// + announcements               (System-wide admin announcements)
// ============================================================================
async function ensureDbInitialized() {
  if (dbInitialized) return;
  if (dbInitPromise) return dbInitPromise;

  dbInitPromise = (async () => {
    try {
      // 1. Visitor Accounts Database
      await dbRun(`
        CREATE TABLE IF NOT EXISTS visitor_accounts (
          email TEXT PRIMARY KEY,
          name TEXT,
          username TEXT,
          authMethod TEXT,
          phone TEXT,
          address TEXT,
          avatarBase64 TEXT,
          createdAt DATETIME DEFAULT CURRENT_TIMESTAMP
        )
      `);
      try {
        await dbRun('ALTER TABLE visitor_accounts ADD COLUMN avatarBase64 TEXT');
      } catch (_) {}
      try {
        await dbRun("ALTER TABLE visitor_accounts ADD COLUMN moodIcon TEXT DEFAULT ''");
      } catch (_) {}
      try {
        await dbRun("ALTER TABLE visitor_accounts ADD COLUMN moodLabel TEXT DEFAULT ''");
      } catch (_) {}

      // 2. Approved Organizer Accounts Database
      await dbRun(`
        CREATE TABLE IF NOT EXISTS organizer_accounts (
          email TEXT PRIMARY KEY,
          name TEXT,
          companyName TEXT,
          kvkNumber TEXT,
          vatNumber TEXT,
          phone TEXT,
          businessAddress TEXT,
          govIdType TEXT,
          govIdNumber TEXT,
          status TEXT DEFAULT 'Approved',
          registeredAt DATETIME DEFAULT CURRENT_TIMESTAMP,
          approvedAt DATETIME DEFAULT CURRENT_TIMESTAMP
        )
      `);

      // 3. Pending Organizer Account Approvals Database
      await dbRun(`
        CREATE TABLE IF NOT EXISTS pending_organizer_accounts (
          email TEXT PRIMARY KEY,
          name TEXT,
          companyName TEXT,
          kvkNumber TEXT,
          vatNumber TEXT,
          phone TEXT,
          businessAddress TEXT,
          govIdType TEXT,
          govIdNumber TEXT,
          status TEXT DEFAULT 'Pending Approval',
          registeredAt DATETIME DEFAULT CURRENT_TIMESTAMP
        )
      `);

      // 4. Published Events Database (Approved Festivals)
      await dbRun(`
        CREATE TABLE IF NOT EXISTS published_events (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          tagline TEXT,
          categoryLabel TEXT,
          dates TEXT,
          city TEXT,
          venueAddress TEXT,
          distanceKm INTEGER,
          priceEur REAL,
          ticketsSoldInApp INTEGER,
          capacity INTEGER,
          genres TEXT,
          howToGetThere TEXT,
          publicTransportInfo TEXT,
          festivalTransportOffer TEXT,
          organizerName TEXT,
          ecoCommitments TEXT,
          primaryColor INTEGER,
          secondaryColor INTEGER,
          isApprovedByAdmin INTEGER DEFAULT 1,
          latitude REAL,
          longitude REAL,
          coverImageLabel TEXT,
          bannerImagePath TEXT,
          ownerType TEXT DEFAULT 'admin',
          ownerEmail TEXT DEFAULT 'admin@festivalbuddy.live',
          createdAt DATETIME DEFAULT CURRENT_TIMESTAMP
        )
      `);
      for (const colSql of [
        "ALTER TABLE published_events ADD COLUMN ownerType TEXT DEFAULT 'admin'",
        "ALTER TABLE published_events ADD COLUMN ownerEmail TEXT DEFAULT 'admin@festivalbuddy.live'",
      ]) {
        try { await dbRun(colSql); } catch (_) {}
      }

      // 5. Pending Event Approvals Database (Awaiting Admin Approval)
      await dbRun(`
        CREATE TABLE IF NOT EXISTS pending_event_approvals (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          tagline TEXT,
          categoryLabel TEXT,
          dates TEXT,
          city TEXT,
          venueAddress TEXT,
          distanceKm INTEGER,
          priceEur REAL,
          ticketsSoldInApp INTEGER,
          capacity INTEGER,
          genres TEXT,
          howToGetThere TEXT,
          publicTransportInfo TEXT,
          festivalTransportOffer TEXT,
          organizerName TEXT,
          ecoCommitments TEXT,
          primaryColor INTEGER,
          secondaryColor INTEGER,
          isApprovedByAdmin INTEGER DEFAULT 0,
          latitude REAL,
          longitude REAL,
          coverImageLabel TEXT,
          bannerImagePath TEXT,
          ownerType TEXT DEFAULT 'admin',
          ownerEmail TEXT DEFAULT 'admin@festivalbuddy.live',
          createdAt DATETIME DEFAULT CURRENT_TIMESTAMP
        )
      `);
      for (const colSql of [
        "ALTER TABLE published_events ADD COLUMN ownerType TEXT DEFAULT 'admin'",
        "ALTER TABLE published_events ADD COLUMN ownerEmail TEXT DEFAULT 'admin@festivalbuddy.live'",
      ]) {
        try { await dbRun(colSql); } catch (_) {}
      }

      // Auto-repair any legacy octet-stream image data URLs to valid image/jpeg
      try {
        await dbRun(`
          UPDATE pending_event_approvals 
          SET bannerImagePath = REPLACE(bannerImagePath, 'data:application/octet-stream;', 'data:image/jpeg;')
          WHERE bannerImagePath LIKE 'data:application/octet-stream;%'
        `);
        await dbRun(`
          UPDATE published_events 
          SET bannerImagePath = REPLACE(bannerImagePath, 'data:application/octet-stream;', 'data:image/jpeg;')
          WHERE bannerImagePath LIKE 'data:application/octet-stream;%'
        `);
      } catch (_) {}

      // 6. Announcements Table
      await dbRun(`
        CREATE TABLE IF NOT EXISTS announcements (
          id TEXT PRIMARY KEY,
          title TEXT NOT NULL,
          message TEXT NOT NULL,
          category TEXT DEFAULT 'Important Notice',
          isActive INTEGER DEFAULT 1,
          createdAt DATETIME DEFAULT CURRENT_TIMESTAMP
        )
      `);

      // 7. Auth Users Table (Priya's Argon2id + RBAC + Brute-force Lockout Schema)
      await dbRun(`
        CREATE TABLE IF NOT EXISTS auth_users (
          id TEXT PRIMARY KEY,
          email TEXT NOT NULL COLLATE NOCASE UNIQUE,
          username TEXT NOT NULL COLLATE NOCASE UNIQUE,
          password_hash TEXT NOT NULL,
          role TEXT NOT NULL DEFAULT 'visitor'
            CHECK (role IN ('visitor', 'organizer', 'admin')),
          status TEXT NOT NULL DEFAULT 'active'
            CHECK (status IN ('active', 'disabled')),
          failed_login_count INTEGER NOT NULL DEFAULT 0,
          failed_login_window_start INTEGER,
          locked_until INTEGER,
          accepted_privacy_version TEXT,
          accepted_terms_version TEXT,
          accepted_terms_at TEXT,
          created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        )
      `);
      for (const colSql of [
        'ALTER TABLE auth_users ADD COLUMN accepted_privacy_version TEXT',
        'ALTER TABLE auth_users ADD COLUMN accepted_terms_version TEXT',
        'ALTER TABLE auth_users ADD COLUMN accepted_terms_at TEXT',
      ]) {
        try { await dbRun(colSql); } catch (_) {}
      }

      // 8. Bearer Auth Sessions Table (for Flutter Mobile + Web Admin + API clients)
      await dbRun(`
        CREATE TABLE IF NOT EXISTS auth_sessions (
          token TEXT PRIMARY KEY,
          user_id TEXT NOT NULL,
          expires_at INTEGER NOT NULL,
          created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        )
      `);

      // 9. Admin Accounts Table (5 seeded team admins: Maruf, Priya, Burcu, Yusuf, Filip)
      await dbRun(`
        CREATE TABLE IF NOT EXISTS admin_accounts (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          username TEXT NOT NULL COLLATE NOCASE UNIQUE,
          email TEXT NOT NULL COLLATE NOCASE UNIQUE,
          password_hash TEXT NOT NULL,
          role TEXT NOT NULL DEFAULT 'admin',
          status TEXT NOT NULL DEFAULT 'active',
          phone TEXT DEFAULT '+31 40 000 0000',
          address TEXT DEFAULT 'Fontys ICT, Eindhoven, Netherlands',
          createdAt DATETIME DEFAULT CURRENT_TIMESTAMP
        )
      `);

      try {
        await dbRun(
          `ALTER TABLE admin_accounts ADD COLUMN phone TEXT DEFAULT '+31 40 000 0000'`
        );
      } catch (_) {}
      try {
        await dbRun(
          `ALTER TABLE admin_accounts ADD COLUMN address TEXT DEFAULT 'Fontys ICT, Eindhoven, Netherlands'`
        );
      } catch (_) {}

      // 10. Email Verification & Password Reset OTP Codes Table
      await dbRun(`
        CREATE TABLE IF NOT EXISTS email_verification_codes (
          id TEXT PRIMARY KEY,
          email TEXT NOT NULL COLLATE NOCASE,
          purpose TEXT NOT NULL CHECK (purpose IN ('signup', 'password_reset')),
          code_hash TEXT NOT NULL,
          attempts INTEGER NOT NULL DEFAULT 0,
          expires_at INTEGER NOT NULL,
          verified_at INTEGER,
          used INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL
        )
      `);

      // 11. Web Admin Inbox & Outbound Mail Table (support@ & noreply@festivalbuddy.live)
      await dbRun(`
        CREATE TABLE IF NOT EXISTS admin_emails (
          id TEXT PRIMARY KEY,
          direction TEXT NOT NULL CHECK (direction IN ('inbound', 'outbound')),
          mailbox TEXT NOT NULL DEFAULT 'support@festivalbuddy.live',
          from_address TEXT NOT NULL,
          to_address TEXT NOT NULL,
          reply_to TEXT,
          subject TEXT NOT NULL DEFAULT '(No Subject)',
          text_body TEXT NOT NULL DEFAULT '',
          html_body TEXT,
          message_id TEXT,
          in_reply_to TEXT,
          sent_by_admin TEXT,
          is_read INTEGER NOT NULL DEFAULT 0,
          created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        )
      `);

      // 12. Account-Bound Festival Tickets Table
      await dbRun(`
        CREATE TABLE IF NOT EXISTS tickets (
          ticketId TEXT PRIMARY KEY,
          festivalId TEXT NOT NULL,
          festivalName TEXT NOT NULL,
          dates TEXT NOT NULL,
          city TEXT NOT NULL,
          ownerEmail TEXT NOT NULL,
          ownerName TEXT NOT NULL,
          purchasedAt TEXT NOT NULL,
          securityHash TEXT NOT NULL,
          includesFreeShuttlePass INTEGER NOT NULL DEFAULT 1,
          reusableCupTokenIncluded INTEGER NOT NULL DEFAULT 1,
          checkedInAt TEXT,
          accessToken TEXT
        )
      `);
      try {
        await dbRun('ALTER TABLE tickets ADD COLUMN accessToken TEXT');
      } catch (_) {}
      for (const colSql of [
        "ALTER TABLE pending_event_approvals ADD COLUMN ownerType TEXT DEFAULT 'organizer'",
        "ALTER TABLE pending_event_approvals ADD COLUMN ownerEmail TEXT",
      ]) {
        try { await dbRun(colSql); } catch (_) {}
      }
      try {
        await dbRun('CREATE INDEX IF NOT EXISTS idx_tickets_owner_email ON tickets(LOWER(ownerEmail))');
        await dbRun('CREATE UNIQUE INDEX IF NOT EXISTS idx_tickets_access_token ON tickets(accessToken)');
      } catch (_) {}

      // 13. Social: QR Friend Tokens, Friendships, Direct & Group Chats, Live Locations
      await dbRun(`
        CREATE TABLE IF NOT EXISTS friend_qr_tokens (
          token TEXT PRIMARY KEY,
          userEmail TEXT NOT NULL,
          expiresAt INTEGER NOT NULL,
          createdAt INTEGER NOT NULL
        )
      `);
      await dbRun(`
        CREATE TABLE IF NOT EXISTS friendships (
          userEmail TEXT NOT NULL,
          friendEmail TEXT NOT NULL,
          createdAt TEXT NOT NULL,
          PRIMARY KEY (userEmail, friendEmail)
        )
      `);
      await dbRun(`
        CREATE TABLE IF NOT EXISTS chat_groups (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          isDirect INTEGER NOT NULL DEFAULT 0,
          createdBy TEXT NOT NULL,
          createdAt TEXT NOT NULL
        )
      `);
      try {
        await dbRun('ALTER TABLE chat_groups ADD COLUMN allowMembersToAdd INTEGER DEFAULT 1');
      } catch (_) {}
      await dbRun(`
        CREATE TABLE IF NOT EXISTS chat_group_members (
          groupId TEXT NOT NULL,
          userEmail TEXT NOT NULL,
          joinedAt TEXT NOT NULL,
          lastReadAt TEXT,
          PRIMARY KEY (groupId, userEmail)
        )
      `);
      try {
        await dbRun('ALTER TABLE chat_group_members ADD COLUMN lastReadAt TEXT');
      } catch (_) {}
      await dbRun(`
        CREATE TABLE IF NOT EXISTS chat_messages (
          id TEXT PRIMARY KEY,
          groupId TEXT NOT NULL,
          senderEmail TEXT NOT NULL,
          senderName TEXT NOT NULL,
          text TEXT NOT NULL,
          sharedLocationLabel TEXT,
          latitude REAL,
          longitude REAL,
          isLiveLocation INTEGER NOT NULL DEFAULT 0,
          liveExpiresAt INTEGER,
          liveStoppedAt TEXT,
          liveDurationLabel TEXT,
          createdAt TEXT NOT NULL
        )
      `);
      for (const colSql of [
        'ALTER TABLE chat_messages ADD COLUMN isLiveLocation INTEGER NOT NULL DEFAULT 0',
        'ALTER TABLE chat_messages ADD COLUMN liveExpiresAt INTEGER',
        'ALTER TABLE chat_messages ADD COLUMN liveStoppedAt TEXT',
        'ALTER TABLE chat_messages ADD COLUMN liveDurationLabel TEXT',
      ]) {
        try { await dbRun(colSql); } catch (_) {}
      }
      try {
        await dbRun('CREATE INDEX IF NOT EXISTS idx_chat_messages_group ON chat_messages(groupId, createdAt)');
      } catch (_) {}
      await dbRun(`
        CREATE TABLE IF NOT EXISTS user_locations (
          userEmail TEXT PRIMARY KEY,
          isSharing INTEGER NOT NULL DEFAULT 0,
          latitude REAL,
          longitude REAL,
          expiresAt INTEGER,
          updatedAt TEXT
        )
      `);

      const defaultAdmins = [
        [
          'admin_maruf',
          'Maruf',
          'maruf',
          'maruf@festivalbuddy.live',
          '$argon2id$v=19$m=19456,t=2,p=1$T15Nr9pau/5tA+FsDOeuOA$2YjqCpupoFxWuGSShPj/GzLW9jI9FIWrR3fcmqGxJto',
        ],
        [
          'admin_priya',
          'Priya',
          'priya',
          'priya@festivalbuddy.live',
          '$argon2id$v=19$m=19456,t=2,p=1$7JT6kfASfUSg//ov4LyAzA$pPJR5BJ6vigY+so2RyX4LOnx44li2Gl8v/kijeI1Pxc',
        ],
        [
          'admin_burcu',
          'Burcu',
          'burcu',
          'burcu@festivalbuddy.live',
          '$argon2id$v=19$m=19456,t=2,p=1$i+IUb+rhhvxeSlq6cDinng$Q/Pr7DDJFOpXaX8G+iKBbHoYN4a4wIpKyUaMbQ+M1Ko',
        ],
        [
          'admin_yusuf',
          'Yusuf',
          'yusuf',
          'yusuf@festivalbuddy.live',
          '$argon2id$v=19$m=19456,t=2,p=1$w0ac/JaG0dZ1yXr78R8YVA$UGiZfAuVIp0qqm3hWY6LvCFZD5kYJp2ufg6v3QCti/U',
        ],
        [
          'admin_filip',
          'Filip',
          'filip',
          'filip@festivalbuddy.live',
          '$argon2id$v=19$m=19456,t=2,p=1$ja1QzO/Pu25IoA9hSL+svA$dR7khLd1Gg/K8JKzHCvgjmOpT6e2IZ1csTLLQCtaTHs',
        ],
      ];

      for (const [adminId, adminName, adminUsername, adminEmail, adminHash] of defaultAdmins) {
        await dbRun(
          `INSERT OR IGNORE INTO admin_accounts (id, name, username, email, password_hash, role, status)
           VALUES (?, ?, ?, ?, ?, 'admin', 'active')`,
          [adminId, adminName, adminUsername, adminEmail, adminHash]
        );
        await dbRun(
          `INSERT OR IGNORE INTO auth_users (id, email, username, password_hash, role, status)
           VALUES (?, ?, ?, ?, 'admin', 'active')`,
          [adminId, adminEmail, adminUsername, adminHash]
        );
      }

      // Seed default announcement if empty
      const annCount = await dbGet('SELECT COUNT(*) AS count FROM announcements');
      if (!annCount || Number(annCount.count) === 0) {
        await dbRun(
          `INSERT INTO announcements (id, title, message, category, isActive)
           VALUES (?, ?, ?, ?, ?)`,
          [
            'ann_welcome_2027',
            '🚀 Welcome to Festival Buddy!',
            'New SDG Water refill stations and zero-emission transit shuttles are now live across all 2027 Netherlands events.',
            'Update',
            1
          ]
        );
      }

      // Seed default Approved Organizer if empty
      const approvedOrgCount = await dbGet('SELECT COUNT(*) AS count FROM organizer_accounts');
      if (!approvedOrgCount || Number(approvedOrgCount.count) === 0) {
        await dbRun(
          `INSERT OR REPLACE INTO organizer_accounts (email, name, companyName, kvkNumber, vatNumber, phone, businessAddress, govIdType, govIdNumber, status)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
          ['organizer@greenpulse.nl', 'Brabant Sustainable Events', 'GreenPulse Events B.V.', '17283940', 'NL863421098B01', '+31 40 123 4567', 'Torenallee 20, 5617 BC Eindhoven', 'Dutch Passport', 'NT1928374', 'Approved']
        );
      }

      // Seed default Pending Organizers if both pending and approved only have the 1 default
      const pendingOrgCount = await dbGet('SELECT COUNT(*) AS count FROM pending_organizer_accounts');
      if ((!pendingOrgCount || Number(pendingOrgCount.count) === 0) && (!approvedOrgCount || Number(approvedOrgCount.count) === 0)) {
        const defaultPendingOrgs = [
          ['pending.organizer@festivals.nl', 'Daan van Dijk', 'Solar Vibe Productions B.V.', '84920194', 'NL81239012B01', '+31 20 892 1100', 'Keizersgracht 421, Amsterdam', 'EU National ID Card', 'NL99283411', 'Pending Approval'],
          ['rave.holland@events.nl', 'Sophie Meijer', 'Neon Nights NL', '99102834', 'NL89910283B01', '+31 10 334 9921', 'Coolsingel 104, Rotterdam', 'Driver License', 'DR-8812903', 'Pending Approval']
        ];
        for (const org of defaultPendingOrgs) {
          await dbRun(
            `INSERT OR REPLACE INTO pending_organizer_accounts (email, name, companyName, kvkNumber, vatNumber, phone, businessAddress, govIdType, govIdNumber, status)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
            org
          );
        }
      }

      // Seed initial 3 approved festivals into published_events if empty
      const pubFestCount = await dbGet('SELECT COUNT(*) AS count FROM published_events');
      if (!pubFestCount || Number(pubFestCount.count) === 0) {
        const defaultEco = JSON.stringify({
          freeDrinkingWater: true,
          firstAidAndQuietZone: true,
          publicTransportIncluded: true,
          bicycleParking: true,
          reusableCupsOnly: true,
          recyclingStations: true,
          renewableEnergy: true,
          safeSpaceStewards: true,
          localEcoPartners: true
        });
        const initialFestivals = [
          [
            'fest_rockfest', 'RockFest', 'RockFest brings two unforgettable days of live music, great food, and festival energy. Discover new artists, enjoy the atmosphere, and make memories with your friends.',
            'Music', '18-19 May', 'Eindhoven / Waalre', 'Genneper Parken, Anton Coolenlaan, Eindhoven',
            6, 35.0, 944, 1000, JSON.stringify(['Music', 'Rock', 'Live Music']),
            'Location · Genneper Parken (Open Park Grounds), Anton Coolenlaan, Eindhoven / Waalre\nPublic transport · Bus 7, 17, or 407 from Eindhoven Centraal to Genneper Parken (10 mins)\nFestival shuttle · Free electric shuttle every 15 mins from Eindhoven Station\nBikes & Parking · Guarded bike hub at Main Entrance & P+R Gennep',
            'Bus 7 / 17 / 407 from Eindhoven Centraal to Genneper Parken',
            'Free electric festival shuttle every 15 mins from Eindhoven Station',
            'Waalre Music Group', defaultEco, 0xFFFFCC00, 0xFFCB30E0, 1, 51.4192, 5.4798, 'RockFest Banner', null
          ],
          [
            'fest_artfest', 'ArtFest', 'Visual arts, interactive sculptures, illuminated galleries & night market.',
            'Arts', '24-25 June', 'Delft', 'Delftse Hout Park, Korftlaan, Delft',
            42, 25.0, 750, 1000, JSON.stringify(['Arts', 'Creative', 'Sculpture']),
            'Location · Delftse Hout Lakeside Park, Korftlaan, Delft\nPublic transport · NS Train to Delft Centraal, then Bus 60 or 62 to Delftse Hout (8 mins)\nBikes & walking · 10-min scenic canal cycle from Delft Centraal, free guarded bike park',
            'NS Train to Delft Centraal + Bus 60/62 to Delftse Hout',
            'Free guarded bicycle parking at Park Entrance',
            'Delft Arts Foundation', defaultEco, 0xFF7C3AED, 0xFF0EA5E9, 1, 52.0178, 4.3845, 'ArtFest Banner', null
          ],
          [
            'fest_foodfest', 'FoodFest', 'Artisan street food trucks, world flavors & acoustic live sessions.',
            'Food', '1-2-3 July', 'Amsterdam', 'Westerpark Event Lawn, Klönneplein, Amsterdam',
            110, 25.0, 1250, 1500, JSON.stringify(['Food', 'Street Food', 'Culinary']),
            'Location · Westerpark / Westergas Event Lawn, Klönneplein, Amsterdam\nPublic transport · Bus 21 from Amsterdam Centraal (7 mins) or Tram 3 to Van Limburg Stirumplein\nBikes · Direct Haarlemmerweg bike lane with free bike racks at North Gate',
            'Bus 21 from Amsterdam Centraal stops at Westerpark North Gate',
            'GVB city transit discount pass included with ticket',
            'Amsterdam Culinary Beats', defaultEco, 0xFFEA580C, 0xFFE11D48, 1, 52.3869, 4.8722, 'FoodFest Banner', null
          ]
        ];

        for (const f of initialFestivals) {
          await dbRun(
            `INSERT OR REPLACE INTO published_events (
              id, name, tagline, categoryLabel, dates, city, venueAddress,
              distanceKm, priceEur, ticketsSoldInApp, capacity, genres,
              howToGetThere, publicTransportInfo, festivalTransportOffer,
              organizerName, ecoCommitments, primaryColor, secondaryColor,
              isApprovedByAdmin, latitude, longitude, coverImageLabel, bannerImagePath
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
            f
          );
        }
      }

      dbInitialized = true;
    } catch (err) {
      console.error('Database initialization error:', err);
    }
  })();

  return dbInitPromise;
}

app.use(async (req, res, next) => {
  await ensureDbInitialized();
  next();
});

function formatEventRow(row, isApproved) {
  return {
    ...row,
    genres: row.genres ? JSON.parse(row.genres) : [],
    ecoCommitments: row.ecoCommitments ? JSON.parse(row.ecoCommitments) : null,
    isApprovedByAdmin: isApproved,
    ownerType: row.ownerType || 'admin',
    ownerEmail: row.ownerEmail || null
  };
}

// ---------------------- API ROUTES ----------------------

// Health check showing all databases
app.get('/api/health', async (req, res) => {
  res.json({
    status: 'ok',
    mode: process.env.TURSO_DATABASE_URL ? 'turso-cloud-sqlite' : 'local-sqlite',
    databases: [
      'visitor_accounts',
      'organizer_accounts',
      'pending_organizer_accounts',
      'published_events',
      'pending_event_approvals',
      'admin_accounts'
    ],
    time: new Date().toISOString()
  });
});

// Image Upload Endpoint (Converts to Base64 Data URL for SQLite storage)
app.post('/api/upload', upload.single('file'), (req, res) => {
  if (!req.file) {
    return res.status(400).json({ error: 'No file uploaded' });
  }
  let mimeType = req.file.mimetype || 'image/jpeg';
  if (mimeType === 'application/octet-stream' || !mimeType.startsWith('image/')) {
    mimeType = 'image/jpeg';
  }
  const base64Data = req.file.buffer.toString('base64');
  const dataUrl = `data:${mimeType};base64,${base64Data}`;

  res.json({
    message: 'File encoded and ready for SQLite storage',
    filename: req.file.originalname,
    url: dataUrl
  });
});

// ============================================================================
// 1. VISITOR ACCOUNTS DATABASE ROUTES (`visitor_accounts`)
// ============================================================================
app.get('/api/visitors', async (req, res) => {
  try {
    const rows = await dbAll(
      'SELECT email, name, username, authMethod, phone, address, createdAt FROM visitor_accounts ORDER BY createdAt DESC'
    );
    res.json(rows);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.post('/api/visitors/register', async (req, res) => {
  try {
    const v = req.body || {};
    const email = String(v.email || '').trim().toLowerCase();
    if (!email) {
      return res.status(400).json({ error: 'Email is required' });
    }
    const existing = await dbGet(
      'SELECT email, name, username, authMethod, phone, address FROM visitor_accounts WHERE LOWER(email) = LOWER(?)',
      [email]
    );
    const incomingName = typeof v.name === 'string' ? v.name.trim() : '';
    const incomingUsername = typeof v.username === 'string' ? v.username.trim() : '';
    const incomingAuth = typeof v.authMethod === 'string' ? v.authMethod.trim() : '';
    const incomingPhone = typeof v.phone === 'string' ? v.phone.trim() : '';
    const incomingAddress = typeof v.address === 'string' ? v.address.trim() : '';

    if (existing) {
      await dbRun(
        `UPDATE visitor_accounts SET
          name = CASE WHEN name IS NULL OR TRIM(name) = '' OR name = 'Festival Visitor' THEN COALESCE(NULLIF(?, ''), name) ELSE name END,
          username = CASE WHEN username IS NULL OR TRIM(username) = '' OR username = '@visitor' THEN COALESCE(NULLIF(?, ''), username) ELSE username END,
          authMethod = COALESCE(NULLIF(?, ''), authMethod),
          phone = CASE WHEN (phone IS NULL OR TRIM(phone) = '') AND ? != '' THEN ? ELSE phone END,
          address = CASE WHEN (address IS NULL OR TRIM(address) = '') AND ? != '' THEN ? ELSE address END
        WHERE email = ?`,
        [
          incomingName,
          incomingUsername,
          incomingAuth,
          incomingPhone,
          incomingPhone,
          incomingAddress,
          incomingAddress,
          existing.email
        ]
      );
    } else {
      await dbRun(
        `INSERT INTO visitor_accounts (email, name, username, authMethod, phone, address)
         VALUES (?, ?, ?, ?, ?, ?)`,
        [
          email,
          incomingName || 'Festival Visitor',
          incomingUsername || '@visitor',
          incomingAuth || 'Email',
          incomingPhone,
          incomingAddress
        ]
      );
    }
    res.status(201).json({ message: 'Visitor saved to visitor_accounts database', email });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/api/visitors/profile', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const row = await dbGet(
      `SELECT email, name, username, authMethod, phone, address, avatarBase64, moodIcon, moodLabel, createdAt
       FROM visitor_accounts WHERE LOWER(email) = LOWER(?)`,
      [user.email]
    );
    if (!row) {
      return res.json({
        email: user.email,
        name: '',
        username: user.username ? `@${user.username}` : '',
        authMethod: 'Email',
        phone: '',
        address: '',
        avatarBase64: null,
        moodIcon: '',
        moodLabel: '',
      });
    }
    res.json(row);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.put('/api/visitors/profile', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const body = req.body || {};
    const hasAvatar = Object.prototype.hasOwnProperty.call(body, 'avatarBase64');
    if (hasAvatar && body.avatarBase64 !== null) {
      if (typeof body.avatarBase64 !== 'string' || body.avatarBase64.length > 2 * 1024 * 1024) {
        return res.status(400).json({ error: 'Avatar image is invalid or exceeds 2MB limit.' });
      }
    }

    const hasMoodIcon = Object.prototype.hasOwnProperty.call(body, 'moodIcon');
    const hasMoodLabel = Object.prototype.hasOwnProperty.call(body, 'moodLabel');
    const email = String(user.email || '').trim().toLowerCase();
    const existing = await dbGet(
      'SELECT email, name, username, authMethod, phone, address, avatarBase64, moodIcon, moodLabel FROM visitor_accounts WHERE LOWER(email) = LOWER(?)',
      [email]
    );

    const nextName = typeof body.name === 'string' && body.name.trim()
      ? body.name.trim()
      : (existing?.name || user.username || 'Festival Visitor');
    const nextPhone = typeof body.phone === 'string'
      ? body.phone.trim()
      : (existing?.phone || '');
    const nextAddress = typeof body.address === 'string'
      ? body.address.trim()
      : (existing?.address || '');
    const nextAvatar = hasAvatar ? body.avatarBase64 : (existing?.avatarBase64 ?? null);
    const nextMoodIcon = hasMoodIcon ? String(body.moodIcon || '').trim().slice(0, 24) : (existing?.moodIcon || '');
    const nextMoodLabel = hasMoodLabel ? String(body.moodLabel || '').trim().slice(0, 32) : (existing?.moodLabel || '');

    if (existing) {
      await dbRun(
        `UPDATE visitor_accounts SET
          name = ?,
          phone = ?,
          address = ?,
          avatarBase64 = ?,
          moodIcon = ?,
          moodLabel = ?
        WHERE email = ?`,
        [nextName, nextPhone, nextAddress, nextAvatar, nextMoodIcon, nextMoodLabel, existing.email]
      );
    } else {
      await dbRun(
        `INSERT INTO visitor_accounts (email, name, username, authMethod, phone, address, avatarBase64, moodIcon, moodLabel)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        [
          email,
          nextName,
          user.username ? `@${user.username}` : '@visitor',
          'Email',
          nextPhone,
          nextAddress,
          nextAvatar,
          nextMoodIcon,
          nextMoodLabel
        ]
      );
    }

    const updated = await dbGet(
      `SELECT email, name, username, authMethod, phone, address, avatarBase64, moodIcon, moodLabel, createdAt
       FROM visitor_accounts WHERE LOWER(email) = LOWER(?)`,
      [email]
    );
    res.json({ ok: true, profile: updated });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ============================================================================
// 2 & 3. ORGANIZER ACCOUNTS & PENDING ORGANIZER APPROVALS ROUTES
// (`organizer_accounts` AND `pending_organizer_accounts`)
// ============================================================================

// GET combined or separated organizers for Admin Panel & App
app.get('/api/organizers', async (req, res) => {
  try {
    const approvedRows = await dbAll('SELECT * FROM organizer_accounts ORDER BY registeredAt DESC');
    const pendingRows = await dbAll('SELECT * FROM pending_organizer_accounts ORDER BY registeredAt DESC');

    const approvedList = approvedRows.map(r => ({
      ...r,
      isApproved: true,
      status: 'Approved'
    }));
    const pendingList = pendingRows.map(r => ({
      ...r,
      isApproved: false,
      status: r.status || 'Pending Approval'
    }));

    res.json([...pendingList, ...approvedList]);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/api/organizers/approved', async (req, res) => {
  try {
    const rows = await dbAll('SELECT * FROM organizer_accounts ORDER BY registeredAt DESC');
    res.json(rows.map(r => ({ ...r, isApproved: true, status: 'Approved' })));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/api/organizers/pending', async (req, res) => {
  try {
    const rows = await dbAll('SELECT * FROM pending_organizer_accounts ORDER BY registeredAt DESC');
    res.json(rows.map(r => ({ ...r, isApproved: false, status: 'Pending Approval' })));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/organizers/register -> Always goes into `pending_organizer_accounts`!
app.post('/api/organizers/register', async (req, res) => {
  try {
    const o = req.body || {};
    const email = String(o.email || '').trim().toLowerCase();
    if (!email) {
      return res.status(400).json({ error: 'Organizer email is required.' });
    }
    // Remove any case-variant or previously approved record before staging as pending
    await dbRun('DELETE FROM organizer_accounts WHERE LOWER(email) = LOWER(?)', [email]);
    await dbRun('DELETE FROM pending_organizer_accounts WHERE LOWER(email) = LOWER(?)', [email]);

    await dbRun(
      `INSERT OR REPLACE INTO pending_organizer_accounts (
        email, name, companyName, kvkNumber, vatNumber, phone,
        businessAddress, govIdType, govIdNumber, status
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'Pending Approval')`,
      [
        email,
        o.name || o.companyName,
        o.companyName || o.name,
        o.kvkNumber || '',
        o.vatNumber || '',
        o.phone || '',
        o.businessAddress || '',
        o.govIdType || 'Dutch Passport',
        o.govIdNumber || ''
      ]
    );
    res.status(201).json({ message: 'Organizer staged in pending_organizer_accounts', email });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/organizers/:email/approve
// If approved == true: moves record from `pending_organizer_accounts` -> `organizer_accounts`
// If approved == false (Rejected): deletes from both tables & cleans up organizer auth row!
app.post('/api/organizers/:email/approve', requireRole('admin'), async (req, res) => {
  try {
    const email = String(req.params.email || '').trim().toLowerCase();
    const { approved } = req.body;

    if (approved) {
      const pending = await dbGet(
        'SELECT * FROM pending_organizer_accounts WHERE LOWER(email) = LOWER(?)',
        [email]
      );
      if (pending) {
        const canonicalEmail = String(pending.email || email).trim().toLowerCase();
        await dbRun(
          `INSERT OR REPLACE INTO organizer_accounts (
            email, name, companyName, kvkNumber, vatNumber, phone,
            businessAddress, govIdType, govIdNumber, status, registeredAt
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'Approved', ?)`,
          [
            canonicalEmail,
            pending.name,
            pending.companyName,
            pending.kvkNumber,
            pending.vatNumber || '',
            pending.phone,
            pending.businessAddress,
            pending.govIdType,
            pending.govIdNumber,
            pending.registeredAt
          ]
        );
        await dbRun('DELETE FROM pending_organizer_accounts WHERE LOWER(email) = LOWER(?)', [email]);
      }
      res.json({ message: `Organizer ${email} approved and moved to organizer_accounts`, approved: true, status: 'Approved' });
    } else {
      // Rejected or deleted: remove completely from organizer tables and organizer auth_users
      await dbRun('DELETE FROM pending_organizer_accounts WHERE LOWER(email) = LOWER(?)', [email]);
      await dbRun('DELETE FROM organizer_accounts WHERE LOWER(email) = LOWER(?)', [email]);
      const orgAuth = await dbGet(
        `SELECT id FROM auth_users WHERE LOWER(email) = LOWER(?) AND role = 'organizer'`,
        [email]
      );
      if (orgAuth) {
        await dbRun('DELETE FROM auth_sessions WHERE user_id = ?', [orgAuth.id]);
        await dbRun(`DELETE FROM auth_users WHERE id = ? AND role = 'organizer'`, [orgAuth.id]);
      }
      res.json({ message: `Organizer ${email} rejected and deleted from databases`, approved: false, deleted: true });
    }
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// DELETE /api/organizers/:email
app.delete('/api/organizers/:email', requireRole('admin'), async (req, res) => {
  try {
    const email = String(req.params.email || '').trim().toLowerCase();
    await dbRun('DELETE FROM pending_organizer_accounts WHERE LOWER(email) = LOWER(?)', [email]);
    await dbRun('DELETE FROM organizer_accounts WHERE LOWER(email) = LOWER(?)', [email]);
    const orgAuth = await dbGet(
      `SELECT id FROM auth_users WHERE LOWER(email) = LOWER(?) AND role = 'organizer'`,
      [email]
    );
    if (orgAuth) {
      await dbRun('DELETE FROM auth_sessions WHERE user_id = ?', [orgAuth.id]);
      await dbRun(`DELETE FROM auth_users WHERE id = ? AND role = 'organizer'`, [orgAuth.id]);
    }
    res.json({ message: `Organizer ${email} permanently deleted` });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ============================================================================
// 4 & 5. PUBLISHED EVENTS & PENDING EVENT APPROVALS ROUTES
// (`published_events` AND `pending_event_approvals`)
// ============================================================================

function isBannerProxyUrl(value) {
  return typeof value === 'string' && /\/api\/festivals\/[^/]+\/banner(?:\?.*)?$/i.test(value.trim());
}

function withCachedBannerUrl(formatted, req) {
  const raw = formatted.bannerImagePath;
  if (typeof raw === 'string' && raw.startsWith('data:image/')) {
    const hash = crypto.createHash('sha1').update(raw).digest('hex').slice(0, 12);
    const proto = (req.headers['x-forwarded-proto'] || req.protocol || 'https').toString().split(',')[0].trim();
    const host = (req.headers['x-forwarded-host'] || req.get('host') || 'festivalbuddy.live').toString().split(',')[0].trim();
    return {
      ...formatted,
      bannerImagePath: `${proto}://${host}/api/festivals/${encodeURIComponent(formatted.id)}/banner?v=${hash}`,
    };
  }
  return formatted;
}

// GET /api/festivals/:id/banner -> Serves festival banner as cacheable binary image
app.get('/api/festivals/:id/banner', async (req, res) => {
  try {
    const id = req.params.id;
    let row = await dbGet('SELECT bannerImagePath FROM published_events WHERE id = ?', [id]);
    if (!row) {
      row = await dbGet('SELECT bannerImagePath FROM pending_event_approvals WHERE id = ?', [id]);
    }
    const raw = row?.bannerImagePath;
    if (!raw || typeof raw !== 'string') {
      return res.status(404).end();
    }
    const match = raw.match(/^data:(image\/[a-zA-Z0-9.+-]+);base64,(.+)$/s);
    if (!match) {
      return res.status(404).end();
    }
    const mime = match[1];
    const buf = Buffer.from(match[2], 'base64');
    res.setHeader('Content-Type', mime);
    res.setHeader('Cache-Control', 'public, max-age=31536000, immutable');
    res.setHeader('Content-Length', buf.length);
    return res.send(buf);
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// GET all festivals (combines published_events + pending_event_approvals)
app.get('/api/festivals', async (req, res) => {
  try {
    const publishedRows = await dbAll('SELECT * FROM published_events ORDER BY createdAt DESC');
    const pendingRows = await dbAll('SELECT * FROM pending_event_approvals ORDER BY createdAt DESC');

    const published = publishedRows.map(r => withCachedBannerUrl(formatEventRow(r, true), req));
    const pending = pendingRows.map(r => withCachedBannerUrl(formatEventRow(r, false), req));

    res.json([...pending, ...published]);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/api/festivals/published', async (req, res) => {
  try {
    const rows = await dbAll('SELECT * FROM published_events ORDER BY createdAt DESC');
    res.json(rows.map(r => withCachedBannerUrl(formatEventRow(r, true), req)));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.get('/api/festivals/pending', async (req, res) => {
  try {
    const rows = await dbAll('SELECT * FROM pending_event_approvals ORDER BY createdAt DESC');
    res.json(rows.map(r => withCachedBannerUrl(formatEventRow(r, false), req)));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/festivals -> Inserts into `pending_event_approvals` (or moves to `published_events` if approved by Admin)
app.post('/api/festivals', async (req, res) => {
  try {
    const f = req.body;
    const isApproved = Boolean(f.isApprovedByAdmin);
    const authUser = await resolveAuthenticatedUser(req);
    const existingPublished = await dbGet(
      'SELECT id, ownerType, ownerEmail, bannerImagePath FROM published_events WHERE id = ?',
      [f.id]
    );
    const existingPending = await dbGet(
      'SELECT id, ownerType, ownerEmail, bannerImagePath FROM pending_event_approvals WHERE id = ?',
      [f.id]
    );
    if (isApproved && !existingPublished) {
      if (!authUser) {
        return res.status(401).json({ error: 'You must be logged in.' });
      }
      if (authUser.role !== 'admin') {
        return res.status(403).json({
          error: 'You do not have permission to perform this action.',
        });
      }
    }
    const targetTable = isApproved ? 'published_events' : 'pending_event_approvals';

    // Determine exact ownership: bind organizer-created events to the exact organizer,
    // and admin-created events to the admin account. Preserve existing ownership on edit.
    const existingOwnerType = existingPublished?.ownerType || existingPending?.ownerType || null;
    const existingOwnerEmail = existingPublished?.ownerEmail || existingPending?.ownerEmail || null;
    let ownerType = existingOwnerType;
    let ownerEmail = existingOwnerEmail;
    if (!ownerType || !ownerEmail) {
      if (authUser && authUser.role === 'organizer') {
        ownerType = 'organizer';
        ownerEmail = String(authUser.email).trim().toLowerCase();
      } else if (authUser && authUser.role === 'admin') {
        ownerType = (f.ownerType === 'organizer' && f.ownerEmail) ? 'organizer' : 'admin';
        ownerEmail = (f.ownerType === 'organizer' && f.ownerEmail)
          ? String(f.ownerEmail).trim().toLowerCase()
          : String(authUser.email).trim().toLowerCase();
      } else {
        ownerType = f.ownerType === 'organizer' ? 'organizer' : (isApproved ? 'admin' : 'organizer');
        ownerEmail = typeof f.ownerEmail === 'string' && f.ownerEmail.trim()
          ? f.ownerEmail.trim().toLowerCase()
          : (ownerType === 'admin' ? 'admin@festivalbuddy.live' : null);
      }
    }

    // If it is being approved, remove it from pending_event_approvals
    if (isApproved) {
      await dbRun('DELETE FROM pending_event_approvals WHERE id = ?', [f.id]);
    }

    const query = `
      INSERT OR REPLACE INTO ${targetTable} (
        id, name, tagline, categoryLabel, dates, city, venueAddress,
        distanceKm, priceEur, ticketsSoldInApp, capacity, genres,
        howToGetThere, publicTransportInfo, festivalTransportOffer,
        organizerName, ecoCommitments, primaryColor, secondaryColor,
        isApprovedByAdmin, latitude, longitude, coverImageLabel, bannerImagePath,
        ownerType, ownerEmail
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    `;

    const existingBanner = existingPublished?.bannerImagePath || existingPending?.bannerImagePath || null;
    const resolvedBannerImagePath = isBannerProxyUrl(f.bannerImagePath)
      ? existingBanner
      : (f.bannerImagePath || existingBanner || null);

    const values = [
      f.id,
      f.name,
      f.tagline || '',
      f.categoryLabel || 'Live Festival',
      f.dates || 'Summer 2027',
      f.city || 'Netherlands',
      f.venueAddress || '',
      f.distanceKm ?? 25,
      f.priceEur ?? 65.0,
      f.ticketsSoldInApp ?? 0,
      f.capacity ?? 5000,
      JSON.stringify(f.genres || []),
      f.howToGetThere || '',
      f.publicTransportInfo || '',
      f.festivalTransportOffer || '',
      f.organizerName || 'Organizer',
      JSON.stringify(f.ecoCommitments || {}),
      f.primaryColor || 0xFF7C3AED,
      f.secondaryColor || 0xFFFF2E93,
      isApproved ? 1 : 0,
      f.latitude || 51.4416,
      f.longitude || 5.4697,
      f.coverImageLabel || 'Custom Cover',
      resolvedBannerImagePath,
      ownerType,
      ownerEmail
    ];

    await dbRun(query, values);
    res.status(201).json({
      message: `Festival saved in ${targetTable}`,
      id: f.id,
      table: targetTable,
      ownerType,
      ownerEmail
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/festivals/:id/approve -> Moves from `pending_event_approvals` to `published_events`
app.post('/api/festivals/:id/approve', requireRole('admin'), async (req, res) => {
  try {
    const festivalId = req.params.id;
    const pending = await dbGet('SELECT * FROM pending_event_approvals WHERE id = ?', [festivalId]);
    if (pending) {
      await dbRun(
        `INSERT OR REPLACE INTO published_events (
          id, name, tagline, categoryLabel, dates, city, venueAddress,
          distanceKm, priceEur, ticketsSoldInApp, capacity, genres,
          howToGetThere, publicTransportInfo, festivalTransportOffer,
          organizerName, ecoCommitments, primaryColor, secondaryColor,
          isApprovedByAdmin, latitude, longitude, coverImageLabel, bannerImagePath,
          ownerType, ownerEmail
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?, ?, ?, ?, ?, ?)`,
        [
          pending.id, pending.name, pending.tagline, pending.categoryLabel,
          pending.dates, pending.city, pending.venueAddress, pending.distanceKm,
          pending.priceEur, pending.ticketsSoldInApp, pending.capacity, pending.genres,
          pending.howToGetThere, pending.publicTransportInfo, pending.festivalTransportOffer,
          pending.organizerName, pending.ecoCommitments, pending.primaryColor,
          pending.secondaryColor, pending.latitude, pending.longitude,
          pending.coverImageLabel, pending.bannerImagePath,
          pending.ownerType || 'organizer',
          pending.ownerEmail || null
        ]
      );
      await dbRun('DELETE FROM pending_event_approvals WHERE id = ?', [festivalId]);
    }
    res.json({ message: 'Festival approved and moved to published_events', id: festivalId });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// PUT / update festival in whichever table it resides
app.put('/api/festivals/:id', requireRole('admin'), async (req, res) => {
  try {
    const festivalId = req.params.id;
    const f = req.body;

    for (const table of ['published_events', 'pending_event_approvals']) {
      await dbRun(
        `UPDATE ${table} SET
          name = COALESCE(?, name),
          tagline = COALESCE(?, tagline),
          categoryLabel = COALESCE(?, categoryLabel),
          dates = COALESCE(?, dates),
          city = COALESCE(?, city),
          venueAddress = COALESCE(?, venueAddress),
          distanceKm = COALESCE(?, distanceKm),
          priceEur = COALESCE(?, priceEur),
          capacity = COALESCE(?, capacity),
          genres = COALESCE(?, genres),
          howToGetThere = COALESCE(?, howToGetThere),
          publicTransportInfo = COALESCE(?, publicTransportInfo),
          festivalTransportOffer = COALESCE(?, festivalTransportOffer),
          organizerName = COALESCE(?, organizerName),
          ecoCommitments = COALESCE(?, ecoCommitments),
          latitude = COALESCE(?, latitude),
          longitude = COALESCE(?, longitude),
          bannerImagePath = COALESCE(?, bannerImagePath)
        WHERE id = ?`,
        [
          f.name ?? null,
          f.tagline ?? null,
          f.categoryLabel ?? null,
          f.dates ?? null,
          f.city ?? null,
          f.venueAddress ?? null,
          f.distanceKm ?? null,
          f.priceEur ?? null,
          f.capacity ?? null,
          f.genres ? JSON.stringify(f.genres) : null,
          f.howToGetThere ?? null,
          f.publicTransportInfo ?? null,
          f.festivalTransportOffer ?? null,
          f.organizerName ?? null,
          f.ecoCommitments ? JSON.stringify(f.ecoCommitments) : null,
          f.latitude ?? null,
          f.longitude ?? null,
          isBannerProxyUrl(f.bannerImagePath) ? null : (f.bannerImagePath ?? null),
          festivalId
        ]
      );
    }

    await dbRun(
      `UPDATE tickets SET
        festivalName = COALESCE(?, festivalName),
        dates = COALESCE(?, dates),
        city = COALESCE(?, city)
      WHERE festivalId = ?`,
      [f.name ?? null, f.dates ?? null, f.city ?? null, festivalId]
    );

    res.json({ message: 'Festival updated successfully', id: festivalId });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// DELETE festival (Reject or Delete removes from both pending_event_approvals and published_events)
app.delete('/api/festivals/:id', requireRole('admin'), async (req, res) => {
  try {
    const festivalId = req.params.id;
    await dbRun('DELETE FROM pending_event_approvals WHERE id = ?', [festivalId]);
    await dbRun('DELETE FROM published_events WHERE id = ?', [festivalId]);
    res.json({ message: 'Festival deleted from databases', id: festivalId });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ---------------------- TICKET ROUTES ----------------------

const TICKETS_SELECT_SQL = `
  SELECT
    t.ticketId,
    t.festivalId,
    COALESCE(p.name, pe.name, t.festivalName) AS festivalName,
    COALESCE(p.dates, pe.dates, t.dates) AS dates,
    COALESCE(p.city, pe.city, t.city) AS city,
    t.ownerEmail,
    t.ownerName,
    t.purchasedAt,
    t.securityHash,
    t.includesFreeShuttlePass,
    t.reusableCupTokenIncluded,
    t.checkedInAt,
    t.accessToken,
    COALESCE(p.ownerType, pe.ownerType, 'admin') AS festivalOwnerType,
    COALESCE(p.ownerEmail, pe.ownerEmail) AS festivalOwnerEmail
  FROM tickets t
  LEFT JOIN published_events p ON p.id = t.festivalId
  LEFT JOIN pending_event_approvals pe ON pe.id = t.festivalId
`;

function formatTicketRow(r) {
  return {
    ticketId: r.ticketId,
    festivalId: r.festivalId,
    festivalName: r.festivalName,
    dates: r.dates,
    city: r.city,
    ownerEmail: r.ownerEmail,
    ownerName: r.ownerName,
    purchasedAt: r.purchasedAt,
    securityHash: r.securityHash,
    accessToken: r.accessToken || r.securityHash || r.ticketId,
    includesFreeShuttlePass: Boolean(r.includesFreeShuttlePass),
    reusableCupTokenIncluded: Boolean(r.reusableCupTokenIncluded),
    checkedInAt: r.checkedInAt || null,
    festivalOwnerType: r.festivalOwnerType || 'admin',
    festivalOwnerEmail: r.festivalOwnerEmail || null
  };
}

app.get('/api/tickets', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    let rows;
    if (user.role === 'organizer' && (req.query.scope === 'organizer' || req.query.scope === 'all')) {
      // Strictly ONLY tickets issued for THIS organizer's own published festivals
      rows = await dbAll(
        `${TICKETS_SELECT_SQL}
         WHERE COALESCE(p.ownerType, pe.ownerType) = 'organizer'
           AND LOWER(COALESCE(p.ownerEmail, pe.ownerEmail)) = LOWER(?)
         ORDER BY t.purchasedAt DESC`,
        [user.email]
      );
    } else if (user.role === 'admin' && req.query.scope === 'all') {
      rows = await dbAll(`${TICKETS_SELECT_SQL} ORDER BY t.purchasedAt DESC`);
    } else {
      rows = await dbAll(
        `${TICKETS_SELECT_SQL} WHERE LOWER(t.ownerEmail) = LOWER(?) ORDER BY t.purchasedAt DESC`,
        [user.email]
      );
    }
    res.json(rows.map(formatTicketRow));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// POST /api/tickets/verify -> Real-time QR-only ticket verification & single-use check-in
app.post('/api/tickets/verify', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user || (user.role !== 'organizer' && user.role !== 'admin')) {
      return res.status(403).json({
        valid: false,
        status: 'unauthorized',
        message: 'Only authenticated organizers can scan and verify festival tickets.',
      });
    }

    const rawInput = String(req.body?.qrPayload || req.body?.accessToken || '').trim();
    if (!rawInput) {
      return res.status(400).json({
        valid: false,
        status: 'invalid',
        message: 'Empty QR code scanned.',
      });
    }

    // Extract permanent access token from `festivalbuddy://ticket/<token>` or raw token
    let token = rawInput;
    if (rawInput.toLowerCase().startsWith('festivalbuddy://ticket/')) {
      token = rawInput.slice('festivalbuddy://ticket/'.length).trim();
    } else if (rawInput.startsWith('{')) {
      try {
        const parsed = JSON.parse(rawInput);
        if (parsed && typeof parsed.accessToken === 'string') {
          token = parsed.accessToken.trim();
        }
      } catch (_) {}
    }

    const row = await dbGet(
      `${TICKETS_SELECT_SQL} WHERE t.accessToken = ? OR t.securityHash = ?`,
      [token, token]
    );

    if (!row) {
      return res.status(404).json({
        valid: false,
        status: 'invalid',
        message: 'Invalid Ticket QR — pass not found in database.',
      });
    }

    // Strict ownership check for organizers (only their own published festivals)
    if (user.role === 'organizer') {
      const festOwnerType = String(row.festivalOwnerType || 'admin').toLowerCase();
      const festOwnerEmail = String(row.festivalOwnerEmail || '').toLowerCase();
      if (festOwnerType !== 'organizer' || festOwnerEmail !== String(user.email).toLowerCase()) {
        return res.status(403).json({
          valid: false,
          status: 'wrong_organizer',
          message: `Ticket belongs to "${row.festivalName}", which is not managed by your organizer account.`,
        });
      }
    }

    // Single-use check-in protection
    if (row.checkedInAt) {
      return res.json({
        valid: false,
        status: 'already_checked_in',
        message: 'Already Checked In — duplicate entry blocked.',
        checkedInAt: row.checkedInAt,
        ticket: formatTicketRow(row),
      });
    }

    const checkedInAt = new Date().toISOString();
    await dbRun(
      'UPDATE tickets SET checkedInAt = ? WHERE ticketId = ?',
      [checkedInAt, row.ticketId]
    );
    const updatedRow = await dbGet(
      `${TICKETS_SELECT_SQL} WHERE t.ticketId = ?`,
      [row.ticketId]
    );

    return res.json({
      valid: true,
      status: 'valid',
      message: `Valid Pass — Checked In (${updatedRow.ownerName})!`,
      checkedInAt,
      ticket: formatTicketRow(updatedRow),
    });
  } catch (err) {
    res.status(500).json({ valid: false, status: 'error', message: err.message });
  }
});

app.post('/api/tickets', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'Please sign in to purchase a festival pass.' });
    }
    const body = req.body || {};
    const festivalId = String(body.festivalId || '').trim();
    if (!festivalId) {
      return res.status(400).json({ error: 'festivalId is required.' });
    }

    let festivalRow = await dbGet(
      'SELECT id, name, dates, city FROM published_events WHERE id = ?',
      [festivalId]
    );
    if (!festivalRow) {
      festivalRow = await dbGet(
        'SELECT id, name, dates, city FROM pending_event_approvals WHERE id = ?',
        [festivalId]
      );
    }
    if (!festivalRow) {
      return res.status(404).json({ error: 'Festival not found.' });
    }

    const rawId = typeof body.ticketId === 'string' && body.ticketId.trim()
      ? body.ticketId.trim()
      : `TKT-${festivalId.replace(/^fest_/, '').slice(0, 3).toUpperCase() || 'FES'}-${Math.floor(10000 + Math.random() * 89999)}`;
    const ownerEmail = String(user.email).trim().toLowerCase();
    const ownerName = typeof body.ownerName === 'string' && body.ownerName.trim()
      ? body.ownerName.trim()
      : (user.name || user.username || ownerEmail.split('@')[0]);
    const purchasedAt = new Date().toISOString();
    const accessToken = `fbt_${crypto.randomBytes(24).toString('hex')}`;
    const securityHash = typeof body.securityHash === 'string' && body.securityHash.trim()
      ? body.securityHash.trim()
      : `SHA256:${crypto.createHash('sha256').update(accessToken).digest('hex').slice(0, 16)}`;
    const includesFreeShuttlePass = body.includesFreeShuttlePass === false ? 0 : 1;
    const reusableCupTokenIncluded = body.reusableCupTokenIncluded === false ? 0 : 1;

    await dbRun(
      `INSERT INTO tickets (
        ticketId, festivalId, festivalName, dates, city,
        ownerEmail, ownerName, purchasedAt, securityHash,
        includesFreeShuttlePass, reusableCupTokenIncluded, accessToken
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        rawId,
        festivalRow.id,
        festivalRow.name,
        festivalRow.dates,
        festivalRow.city,
        ownerEmail,
        ownerName,
        purchasedAt,
        securityHash,
        includesFreeShuttlePass,
        reusableCupTokenIncluded,
        accessToken
      ]
    );

    await dbRun(
      'UPDATE published_events SET ticketsSoldInApp = COALESCE(ticketsSoldInApp, 0) + 1 WHERE id = ?',
      [festivalRow.id]
    );

    const savedRow = await dbGet(`${TICKETS_SELECT_SQL} WHERE t.ticketId = ?`, [rawId]);
    res.status(201).json(formatTicketRow(savedRow));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.delete('/api/tickets/:ticketId', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const ticketId = req.params.ticketId;
    if (user.role === 'admin') {
      await dbRun('DELETE FROM tickets WHERE ticketId = ?', [ticketId]);
    } else {
      await dbRun(
        'DELETE FROM tickets WHERE ticketId = ? AND LOWER(ownerEmail) = LOWER(?)',
        [ticketId, user.email]
      );
    }
    res.json({ ok: true, ticketId });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.post('/api/tickets/:ticketId/checkin', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    if (user.role !== 'organizer' && user.role !== 'admin') {
      return res.status(403).json({ error: 'You do not have permission to perform this action.' });
    }
    const ticketId = req.params.ticketId;
    const nowIso = new Date().toISOString();
    await dbRun(
      'UPDATE tickets SET checkedInAt = COALESCE(checkedInAt, ?) WHERE ticketId = ?',
      [nowIso, ticketId]
    );
    const updatedRow = await dbGet(`${TICKETS_SELECT_SQL} WHERE t.ticketId = ?`, [ticketId]);
    if (!updatedRow) {
      return res.status(404).json({ error: 'Ticket not found.' });
    }
    res.json(formatTicketRow(updatedRow));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ---------------------- SOCIAL, QR FRIENDS, CHAT & LIVE LOCATION ROUTES ----------------------

async function buildFriendProfilePayload(friendEmail) {
  const email = String(friendEmail || '').trim().toLowerCase();
  const authRow = await dbGet(
    'SELECT id, email, username, role, status FROM auth_users WHERE LOWER(email) = LOWER(?)',
    [email]
  );
  const visitorRow = await dbGet(
    'SELECT name, username, avatarBase64, moodIcon, moodLabel FROM visitor_accounts WHERE LOWER(email) = LOWER(?)',
    [email]
  );
  const locRow = await dbGet(
    'SELECT isSharing, latitude, longitude, expiresAt, updatedAt FROM user_locations WHERE LOWER(userEmail) = LOWER(?)',
    [email]
  );

  const now = Date.now();
  const isLocationLive = Boolean(
    locRow &&
    Number(locRow.isSharing) === 1 &&
    locRow.latitude != null &&
    locRow.longitude != null &&
    (locRow.expiresAt == null || Number(locRow.expiresAt) > now)
  );

  const displayName = (visitorRow?.name && visitorRow.name !== 'Festival Visitor')
    ? visitorRow.name
    : (authRow?.username || email.split('@')[0]);
  const rawUsername = visitorRow?.username || (authRow?.username ? `@${authRow.username}` : `@${email.split('@')[0]}`);
  const username = rawUsername.startsWith('@') ? rawUsername : `@${rawUsername}`;

  return {
    id: email,
    email,
    name: displayName,
    username,
    avatarBase64: visitorRow?.avatarBase64 || null,
    moodIcon: visitorRow?.moodIcon || '',
    moodLabel: visitorRow?.moodLabel || '',
    isLocationLive,
    latitude: isLocationLive ? Number(locRow.latitude) : null,
    longitude: isLocationLive ? Number(locRow.longitude) : null,
    locationUpdatedAt: isLocationLive ? locRow.updatedAt : null,
    locationExpiresAt: isLocationLive && locRow.expiresAt != null
      ? new Date(Number(locRow.expiresAt)).toISOString()
      : null,
  };
}

// Generate short-lived (10-min) QR token for verified users
app.post('/api/social/qr-token', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const email = String(user.email).trim().toLowerCase();
    const now = Date.now();
    const expiresAt = now + 10 * 60 * 1000;
    const token = crypto.randomBytes(18).toString('hex');

    await dbRun('DELETE FROM friend_qr_tokens WHERE expiresAt <= ? OR LOWER(userEmail) = LOWER(?)', [now, email]);
    await dbRun(
      'INSERT INTO friend_qr_tokens (token, userEmail, expiresAt, createdAt) VALUES (?, ?, ?, ?)',
      [token, email, expiresAt, now]
    );

    res.status(201).json({
      token,
      qrPayload: `FB-FRIEND:${token}`,
      expiresAt: new Date(expiresAt).toISOString(),
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Connect two verified accounts immediately by scanning QR payload
app.post('/api/social/friends/connect-qr', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const body = req.body || {};
    const raw = String(body.qrPayload || body.token || '').trim();
    const token = raw.startsWith('FB-FRIEND:') ? raw.slice('FB-FRIEND:'.length).trim() : raw;
    if (!token) {
      return res.status(400).json({ error: 'Invalid friend QR code.' });
    }

    const row = await dbGet(
      'SELECT token, userEmail, expiresAt FROM friend_qr_tokens WHERE token = ?',
      [token]
    );
    if (!row) {
      return res.status(404).json({ error: 'QR code not found or already replaced.' });
    }
    if (Number(row.expiresAt) <= Date.now()) {
      await dbRun('DELETE FROM friend_qr_tokens WHERE token = ?', [token]);
      return res.status(410).json({ error: 'This friend QR code has expired. Ask your friend to refresh it.' });
    }

    const myEmail = String(user.email).trim().toLowerCase();
    const friendEmail = String(row.userEmail).trim().toLowerCase();
    if (myEmail === friendEmail) {
      return res.status(400).json({ error: 'You cannot scan your own QR code.' });
    }

    const friendAuth = await dbGet(
      'SELECT id, status FROM auth_users WHERE LOWER(email) = LOWER(?)',
      [friendEmail]
    );
    if (!friendAuth || friendAuth.status !== 'active') {
      return res.status(403).json({ error: 'This account is not verified/active.' });
    }

    const nowIso = new Date().toISOString();
    await dbRun(
      'INSERT OR IGNORE INTO friendships (userEmail, friendEmail, createdAt) VALUES (?, ?, ?)',
      [myEmail, friendEmail, nowIso]
    );
    await dbRun(
      'INSERT OR IGNORE INTO friendships (userEmail, friendEmail, createdAt) VALUES (?, ?, ?)',
      [friendEmail, myEmail, nowIso]
    );

    const friendProfile = await buildFriendProfilePayload(friendEmail);
    res.status(201).json({ ok: true, friend: friendProfile });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// List connected friends + live location (when actively sharing & not expired)
app.get('/api/social/friends', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const myEmail = String(user.email).trim().toLowerCase();
    const rows = await dbAll(
      'SELECT friendEmail FROM friendships WHERE LOWER(userEmail) = LOWER(?) ORDER BY createdAt DESC',
      [myEmail]
    );
    const friends = [];
    for (const r of rows) {
      friends.push(await buildFriendProfilePayload(r.friendEmail));
    }
    res.json(friends);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Unfriend mutually (immediately revokes DM & live location visibility)
app.delete('/api/social/friends/:friendEmail', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const myEmail = String(user.email).trim().toLowerCase();
    const friendEmail = decodeURIComponent(req.params.friendEmail || '').trim().toLowerCase();
    await dbRun(
      'DELETE FROM friendships WHERE (LOWER(userEmail) = ? AND LOWER(friendEmail) = ?) OR (LOWER(userEmail) = ? AND LOWER(friendEmail) = ?)',
      [myEmail, friendEmail, friendEmail, myEmail]
    );
    res.json({ ok: true, friendEmail });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// List user's chat groups & 1-on-1 direct chats
app.get('/api/social/groups', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const myEmail = String(user.email).trim().toLowerCase();
    const groups = await dbAll(
      `SELECT g.id, g.name, g.isDirect, g.createdBy, g.createdAt, g.allowMembersToAdd, m.lastReadAt
       FROM chat_groups g
       INNER JOIN chat_group_members m ON m.groupId = g.id
       WHERE LOWER(m.userEmail) = ?
       ORDER BY g.createdAt DESC`,
      [myEmail]
    );

    const out = [];
    for (const g of groups) {
      const members = await dbAll(
        'SELECT userEmail FROM chat_group_members WHERE groupId = ?',
        [g.id]
      );
      const memberEmails = members.map(m => String(m.userEmail).toLowerCase());
      const isDirect = Number(g.isDirect) === 1;
      let otherUserEmail = null;
      let displayName = g.name;

      if (isDirect) {
        otherUserEmail = memberEmails.find(e => e !== myEmail) || null;
        if (otherUserEmail) {
          const stillFriends = await dbGet(
            'SELECT 1 FROM friendships WHERE LOWER(userEmail) = ? AND LOWER(friendEmail) = ?',
            [myEmail, otherUserEmail]
          );
          if (!stillFriends) continue;
          const profile = await buildFriendProfilePayload(otherUserEmail);
          displayName = profile.name;
        }
      }

      const lastMsg = await dbGet(
        'SELECT text, sharedLocationLabel, senderEmail, senderName, createdAt FROM chat_messages WHERE groupId = ? ORDER BY createdAt DESC LIMIT 1',
        [g.id]
      );

      const unreadRow = g.lastReadAt
        ? await dbGet(
            `SELECT COUNT(*) AS count FROM chat_messages
             WHERE groupId = ? AND LOWER(senderEmail) != ? AND createdAt > ?`,
            [g.id, myEmail, g.lastReadAt]
          )
        : await dbGet(
            `SELECT COUNT(*) AS count FROM chat_messages
             WHERE groupId = ? AND LOWER(senderEmail) != ?`,
            [g.id, myEmail]
          );

      out.push({
        id: g.id,
        name: displayName,
        isDirect,
        otherUserEmail,
        createdBy: String(g.createdBy || '').toLowerCase(),
        allowMembersToAdd: Number(g.allowMembersToAdd ?? 1) === 1,
        memberIds: memberEmails,
        lastMessageText: lastMsg ? (decrypt(lastMsg.text) || decrypt(lastMsg.sharedLocationLabel) || '') : null,
        lastMessageSender: lastMsg ? lastMsg.senderName : null,
        lastMessageIsMe: lastMsg ? String(lastMsg.senderEmail).toLowerCase() === myEmail : false,
        lastMessageAt: lastMsg ? lastMsg.createdAt : g.createdAt,
        unreadCount: unreadRow ? Number(unreadRow.count) : 0,
      });
    }

    out.sort((a, b) => String(b.lastMessageAt || '').localeCompare(String(a.lastMessageAt || '')));
    res.json(out);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Create multi-friend group or open/create 1-on-1 direct chat
app.post('/api/social/groups', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const myEmail = String(user.email).trim().toLowerCase();
    const body = req.body || {};
    const nowIso = new Date().toISOString();

    if (body.isDirect) {
      const friendEmail = String(body.friendEmail || '').trim().toLowerCase();
      if (!friendEmail || friendEmail === myEmail) {
        return res.status(400).json({ error: 'Valid friendEmail is required.' });
      }
      const isFriend = await dbGet(
        'SELECT 1 FROM friendships WHERE LOWER(userEmail) = ? AND LOWER(friendEmail) = ?',
        [myEmail, friendEmail]
      );
      if (!isFriend) {
        return res.status(403).json({ error: 'You can only message connected friends.' });
      }
      const pair = [myEmail, friendEmail].sort();
      const dmHash = crypto.createHash('sha256').update(pair.join('|')).digest('hex').slice(0, 16);
      const dmId = `dm_${dmHash}`;

      const existing = await dbGet('SELECT id FROM chat_groups WHERE id = ?', [dmId]);
      if (!existing) {
        await dbRun(
          'INSERT INTO chat_groups (id, name, isDirect, createdBy, createdAt) VALUES (?, ?, 1, ?, ?)',
          [dmId, 'Direct Chat', myEmail, nowIso]
        );
      }
      await dbRun(
        'INSERT OR IGNORE INTO chat_group_members (groupId, userEmail, joinedAt) VALUES (?, ?, ?)',
        [dmId, myEmail, nowIso]
      );
      await dbRun(
        'INSERT OR IGNORE INTO chat_group_members (groupId, userEmail, joinedAt) VALUES (?, ?, ?)',
        [dmId, friendEmail, nowIso]
      );

      const profile = await buildFriendProfilePayload(friendEmail);
      return res.status(200).json({
        id: dmId,
        name: profile.name,
        isDirect: true,
        otherUserEmail: friendEmail,
        memberIds: pair,
        lastMessageText: null,
        lastMessageAt: nowIso,
      });
    }

    const groupName = String(body.name || '').trim().slice(0, 50);
    if (!groupName) {
      return res.status(400).json({ error: 'Group name is required.' });
    }
    const rawMembers = Array.isArray(body.memberEmails) ? body.memberEmails : [];
    const validMembers = new Set([myEmail]);
    for (const m of rawMembers) {
      const candidate = String(m || '').trim().toLowerCase();
      if (!candidate || candidate === myEmail) continue;
      const isFriend = await dbGet(
        'SELECT 1 FROM friendships WHERE LOWER(userEmail) = ? AND LOWER(friendEmail) = ?',
        [myEmail, candidate]
      );
      if (isFriend) validMembers.add(candidate);
    }

    const allowMembersToAdd = body.allowMembersToAdd === false ? 0 : 1;
    const groupId = `grp_${Date.now()}_${crypto.randomBytes(4).toString('hex')}`;
    await dbRun(
      'INSERT INTO chat_groups (id, name, isDirect, createdBy, createdAt, allowMembersToAdd) VALUES (?, ?, 0, ?, ?, ?)',
      [groupId, groupName, myEmail, nowIso, allowMembersToAdd]
    );
    for (const email of validMembers) {
      await dbRun(
        'INSERT OR IGNORE INTO chat_group_members (groupId, userEmail, joinedAt) VALUES (?, ?, ?)',
        [groupId, email, nowIso]
      );
    }

    res.status(201).json({
      id: groupId,
      name: groupName,
      isDirect: false,
      otherUserEmail: null,
      createdBy: myEmail,
      allowMembersToAdd: allowMembersToAdd === 1,
      memberIds: Array.from(validMembers),
      lastMessageText: null,
      lastMessageAt: nowIso,
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Update group settings (admin only — e.g. allowMembersToAdd)
app.patch('/api/social/groups/:groupId/settings', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) return res.status(401).json({ error: 'You must be logged in.' });
    const myEmail = String(user.email).trim().toLowerCase();
    const { groupId } = req.params;
    const group = await dbGet('SELECT id, createdBy, isDirect FROM chat_groups WHERE id = ?', [groupId]);
    if (!group || Number(group.isDirect) === 1) {
      return res.status(404).json({ error: 'Group not found.' });
    }
    if (String(group.createdBy || '').toLowerCase() !== myEmail) {
      return res.status(403).json({ error: 'Only the group admin can change group settings.' });
    }
    const allow = req.body?.allowMembersToAdd ? 1 : 0;
    await dbRun('UPDATE chat_groups SET allowMembersToAdd = ? WHERE id = ?', [allow, groupId]);
    return res.json({ ok: true, groupId, allowMembersToAdd: allow === 1 });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// Add members to a group (admin always allowed; members allowed only if allowMembersToAdd == 1)
app.post('/api/social/groups/:groupId/members', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) return res.status(401).json({ error: 'You must be logged in.' });
    const myEmail = String(user.email).trim().toLowerCase();
    const { groupId } = req.params;
    const group = await dbGet('SELECT id, createdBy, isDirect, allowMembersToAdd FROM chat_groups WHERE id = ?', [groupId]);
    if (!group || Number(group.isDirect) === 1) {
      return res.status(404).json({ error: 'Group not found.' });
    }
    const isMember = await dbGet(
      'SELECT 1 FROM chat_group_members WHERE groupId = ? AND LOWER(userEmail) = ?',
      [groupId, myEmail]
    );
    if (!isMember) return res.status(403).json({ error: 'Not a member of this group.' });
    const isAdmin = String(group.createdBy || '').toLowerCase() === myEmail;
    const membersAllowed = Number(group.allowMembersToAdd ?? 1) === 1;
    if (!isAdmin && !membersAllowed) {
      return res.status(403).json({ error: 'Only the group admin can add people to this group.' });
    }
    const rawMembers = Array.isArray(req.body?.memberEmails) ? req.body.memberEmails : [];
    const nowIso = new Date().toISOString();
    const added = [];
    for (const m of rawMembers) {
      const candidate = String(m || '').trim().toLowerCase();
      if (!candidate || candidate === myEmail) continue;
      const isFriend = await dbGet(
        'SELECT 1 FROM friendships WHERE LOWER(userEmail) = ? AND LOWER(friendEmail) = ?',
        [myEmail, candidate]
      );
      if (isFriend) {
        await dbRun(
          'INSERT OR IGNORE INTO chat_group_members (groupId, userEmail, joinedAt) VALUES (?, ?, ?)',
          [groupId, candidate, nowIso]
        );
        added.push(candidate);
      }
    }
    const members = await dbAll('SELECT userEmail FROM chat_group_members WHERE groupId = ?', [groupId]);
    return res.json({
      ok: true,
      added,
      memberIds: members.map(m => String(m.userEmail).toLowerCase()),
    });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// Remove a member from a group (admin only)
app.delete('/api/social/groups/:groupId/members/:memberEmail', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) return res.status(401).json({ error: 'You must be logged in.' });
    const myEmail = String(user.email).trim().toLowerCase();
    const { groupId } = req.params;
    const targetEmail = decodeURIComponent(req.params.memberEmail || '').trim().toLowerCase();
    const group = await dbGet('SELECT id, createdBy, isDirect FROM chat_groups WHERE id = ?', [groupId]);
    if (!group || Number(group.isDirect) === 1) {
      return res.status(404).json({ error: 'Group not found.' });
    }
    if (String(group.createdBy || '').toLowerCase() !== myEmail) {
      return res.status(403).json({ error: 'Only the group admin can remove members.' });
    }
    if (!targetEmail || targetEmail === myEmail) {
      return res.status(400).json({ error: 'Invalid member to remove.' });
    }
    await dbRun(
      'DELETE FROM chat_group_members WHERE groupId = ? AND LOWER(userEmail) = ?',
      [groupId, targetEmail]
    );
    const members = await dbAll('SELECT userEmail FROM chat_group_members WHERE groupId = ?', [groupId]);
    return res.json({
      ok: true,
      removed: targetEmail,
      memberIds: members.map(m => String(m.userEmail).toLowerCase()),
    });
  } catch (err) {
    return res.status(500).json({ error: err.message });
  }
});

// Mark a group or DM as read for the current user
app.post('/api/social/groups/:groupId/read', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const myEmail = String(user.email).trim().toLowerCase();
    const groupId = req.params.groupId;
    const nowIso = new Date().toISOString();
    await dbRun(
      'UPDATE chat_group_members SET lastReadAt = ? WHERE groupId = ? AND LOWER(userEmail) = ?',
      [nowIso, groupId, myEmail]
    );
    res.json({ ok: true, groupId, lastReadAt: nowIso });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Leave a group chat (deletes group & messages if empty)
app.delete('/api/social/groups/:groupId/leave', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const myEmail = String(user.email).trim().toLowerCase();
    const groupId = req.params.groupId;
    await dbRun(
      'DELETE FROM chat_group_members WHERE groupId = ? AND LOWER(userEmail) = ?',
      [groupId, myEmail]
    );
    const remaining = await dbGet(
      'SELECT COUNT(*) AS count FROM chat_group_members WHERE groupId = ?',
      [groupId]
    );
    if (!remaining || Number(remaining.count) === 0) {
      await dbRun('DELETE FROM chat_messages WHERE groupId = ?', [groupId]);
      await dbRun('DELETE FROM chat_groups WHERE id = ?', [groupId]);
    }
    res.json({ ok: true, groupId });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Get messages for a group or DM
app.get('/api/social/groups/:groupId/messages', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const myEmail = String(user.email).trim().toLowerCase();
    const groupId = req.params.groupId;
    const isMember = await dbGet(
      'SELECT 1 FROM chat_group_members WHERE groupId = ? AND LOWER(userEmail) = ?',
      [groupId, myEmail]
    );
    if (!isMember) {
      return res.status(403).json({ error: 'You are not a member of this chat.' });
    }
    const rows = await dbAll(
      `SELECT id, groupId, senderEmail, senderName, text, sharedLocationLabel,
              latitude, longitude, isLiveLocation, liveExpiresAt, liveStoppedAt,
              liveDurationLabel, createdAt
       FROM chat_messages
       WHERE groupId = ?
       ORDER BY createdAt ASC`,
      [groupId]
    );
    const nowMs = Date.now();
    res.json(rows.map(r => {
      const isLive = Number(r.isLiveLocation) === 1;
      const isLiveActive = Boolean(
        isLive &&
        !r.liveStoppedAt &&
        (r.liveExpiresAt == null || Number(r.liveExpiresAt) > nowMs)
      );
      return {
        id: r.id,
        groupId: r.groupId,
        senderEmail: r.senderEmail,
        senderName: r.senderName,
        isMe: String(r.senderEmail).toLowerCase() === myEmail,
        text: decrypt(r.text),
        sharedLocationLabel: decrypt(r.sharedLocationLabel) || null,
        latitude: r.latitude != null ? Number(r.latitude) : null,
        longitude: r.longitude != null ? Number(r.longitude) : null,
        isLiveLocation: isLive,
        isLiveActive,
        liveExpiresAt: r.liveExpiresAt != null ? new Date(Number(r.liveExpiresAt)).toISOString() : null,
        liveStoppedAt: r.liveStoppedAt || null,
        liveDurationLabel: r.liveDurationLabel || null,
        timestamp: r.createdAt,
      };
    }));
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Send a text or location-pin / live-location message
app.post('/api/social/groups/:groupId/messages', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const myEmail = String(user.email).trim().toLowerCase();
    const groupId = req.params.groupId;
    const isMember = await dbGet(
      'SELECT 1 FROM chat_group_members WHERE groupId = ? AND LOWER(userEmail) = ?',
      [groupId, myEmail]
    );
    if (!isMember) {
      return res.status(403).json({ error: 'You are not a member of this chat.' });
    }

    const groupRow = await dbGet('SELECT isDirect FROM chat_groups WHERE id = ?', [groupId]);
    if (groupRow && Number(groupRow.isDirect) === 1) {
      const other = await dbGet(
        'SELECT userEmail FROM chat_group_members WHERE groupId = ? AND LOWER(userEmail) != ?',
        [groupId, myEmail]
      );
      if (other) {
        const stillFriends = await dbGet(
          'SELECT 1 FROM friendships WHERE LOWER(userEmail) = ? AND LOWER(friendEmail) = ?',
          [myEmail, String(other.userEmail).toLowerCase()]
        );
        if (!stillFriends) {
          return res.status(403).json({ error: 'You are no longer connected with this user.' });
        }
      }
    }

    const body = req.body || {};
    const text = String(body.text || '').trim().slice(0, 600);
    const sharedLocationLabel = typeof body.sharedLocationLabel === 'string' && body.sharedLocationLabel.trim()
      ? body.sharedLocationLabel.trim().slice(0, 120)
      : null;
    const latitude = body.latitude != null ? Number(body.latitude) : null;
    const longitude = body.longitude != null ? Number(body.longitude) : null;
    const isLiveLocation = Boolean(body.isLiveLocation);
    const durationMinutes = body.durationMinutes != null ? Number(body.durationMinutes) : null;
    const liveDurationLabel = typeof body.liveDurationLabel === 'string' && body.liveDurationLabel.trim()
      ? body.liveDurationLabel.trim().slice(0, 40)
      : (isLiveLocation ? (durationMinutes ? `${durationMinutes} min` : 'Until stopped') : null);
    const nowMs = Date.now();
    const liveExpiresAt = (isLiveLocation && durationMinutes != null && durationMinutes > 0)
      ? nowMs + durationMinutes * 60 * 1000
      : null;

    if (!text && !sharedLocationLabel && !isLiveLocation) {
      return res.status(400).json({ error: 'Message text or location is required.' });
    }

    const visitorRow = await dbGet(
      'SELECT name FROM visitor_accounts WHERE LOWER(email) = LOWER(?)',
      [myEmail]
    );
    const senderName = (visitorRow?.name && visitorRow.name !== 'Festival Visitor')
      ? visitorRow.name
      : (user.name || user.username || myEmail.split('@')[0]);

    const msgId = `msg_${nowMs}_${crypto.randomBytes(4).toString('hex')}`;
    const nowIso = new Date(nowMs).toISOString();

    await dbRun(
  `INSERT INTO chat_messages (
     id, groupId, senderEmail, senderName, text, sharedLocationLabel,
     latitude, longitude, isLiveLocation, liveExpiresAt, liveStoppedAt, liveDurationLabel, createdAt
   ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?)`,
  [
    msgId,
    groupId,
    myEmail,
    senderName,
    encrypt(text),
    encrypt(sharedLocationLabel),
    latitude,
    longitude,
    isLiveLocation ? 1 : 0,
    liveExpiresAt,
    liveDurationLabel,
    nowIso
  ]
);

    res.status(201).json({
      id: msgId,
      groupId,
      senderEmail: myEmail,
      senderName,
      isMe: true,
      text,
      sharedLocationLabel,
      latitude,
      longitude,
      isLiveLocation,
      isLiveActive: isLiveLocation,
      liveExpiresAt: liveExpiresAt != null ? new Date(liveExpiresAt).toISOString() : null,
      liveStoppedAt: null,
      liveDurationLabel,
      timestamp: nowIso,
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Update coordinates for an active per-chat live location message
app.put('/api/social/groups/:groupId/messages/:messageId/location', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const myEmail = String(user.email).trim().toLowerCase();
    const { groupId, messageId } = req.params;
    const body = req.body || {};
    const latitude = body.latitude != null ? Number(body.latitude) : null;
    const longitude = body.longitude != null ? Number(body.longitude) : null;
    if (latitude == null || longitude == null) {
      return res.status(400).json({ error: 'latitude and longitude are required.' });
    }
    await dbRun(
      `UPDATE chat_messages
       SET latitude = ?, longitude = ?
       WHERE id = ? AND groupId = ? AND LOWER(senderEmail) = ? AND isLiveLocation = 1 AND liveStoppedAt IS NULL`,
      [latitude, longitude, messageId, groupId, myEmail]
    );
    res.json({ ok: true, messageId, latitude, longitude });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Stop sharing a per-chat live location message
app.post('/api/social/groups/:groupId/messages/:messageId/stop-live', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const myEmail = String(user.email).trim().toLowerCase();
    const { groupId, messageId } = req.params;
    const nowIso = new Date().toISOString();
    await dbRun(
      `UPDATE chat_messages
       SET liveStoppedAt = COALESCE(liveStoppedAt, ?)
       WHERE id = ? AND groupId = ? AND LOWER(senderEmail) = ? AND isLiveLocation = 1`,
      [nowIso, messageId, groupId, myEmail]
    );
    res.json({ ok: true, messageId, liveStoppedAt: nowIso });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// Update user's live location sharing state & coordinates (durationMinutes: 15, 30, 60, or null)
app.put('/api/social/location', async (req, res) => {
  try {
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      return res.status(401).json({ error: 'You must be logged in.' });
    }
    const myEmail = String(user.email).trim().toLowerCase();
    const body = req.body || {};
    const isSharing = Boolean(body.isSharing);
    const latitude = body.latitude != null ? Number(body.latitude) : null;
    const longitude = body.longitude != null ? Number(body.longitude) : null;
    const durationMinutes = body.durationMinutes != null ? Number(body.durationMinutes) : null;
    const now = Date.now();
    const expiresAt = (isSharing && durationMinutes != null && durationMinutes > 0)
      ? now + durationMinutes * 60 * 1000
      : null;
    const updatedAt = new Date(now).toISOString();

    await dbRun(
      `INSERT INTO user_locations (userEmail, isSharing, latitude, longitude, expiresAt, updatedAt)
       VALUES (?, ?, ?, ?, ?, ?)
       ON CONFLICT(userEmail) DO UPDATE SET
         isSharing = excluded.isSharing,
         latitude = COALESCE(excluded.latitude, user_locations.latitude),
         longitude = COALESCE(excluded.longitude, user_locations.longitude),
         expiresAt = excluded.expiresAt,
         updatedAt = excluded.updatedAt`,
      [myEmail, isSharing ? 1 : 0, latitude, longitude, expiresAt, updatedAt]
    );

    res.json({
      ok: true,
      isSharing,
      expiresAt: expiresAt != null ? new Date(expiresAt).toISOString() : null,
      updatedAt,
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ---------------------- ANNOUNCEMENT ROUTES ----------------------

app.get('/api/announcements', async (req, res) => {
  try {
    const rows = await dbAll('SELECT * FROM announcements WHERE isActive = 1 ORDER BY createdAt DESC');
    const announcements = rows.map(r => ({
      ...r,
      isActive: Boolean(r.isActive)
    }));
    res.json(announcements);
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.post('/api/announcements', requireRole('admin'), async (req, res) => {
  try {
    const a = req.body;
    const id = a.id || `ann_${Date.now()}`;
    await dbRun(
      `INSERT OR REPLACE INTO announcements (id, title, message, category, isActive)
       VALUES (?, ?, ?, ?, ?)`,
      [
        id,
        a.title || 'Important Notice',
        a.message || '',
        a.category || 'Update',
        a.isActive !== undefined ? (a.isActive ? 1 : 0) : 1
      ]
    );
    res.status(201).json({ message: 'Announcement published', id: id });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

app.delete('/api/announcements/:id', requireRole('admin'), async (req, res) => {
  try {
    const id = req.params.id;
    const result = await dbRun('DELETE FROM announcements WHERE id = ?', [id]);
    res.json({ message: 'Announcement deleted', id: id, changes: result.changes });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// ============================================================================
// 6. SECURITY AUTH & RBAC ROUTES (`/api/auth/*` — Argon2id + Lockout + Session)
// Integrated from origin/cyber (Priya's security prototype)
// ============================================================================
const ARGON2_OPTIONS = {
  type: argon2.argon2id,
  memoryCost: 19456,
  timeCost: 2,
  parallelism: 1,
};
const SESSION_TTL_MS = 7 * 24 * 60 * 60 * 1000;

function logSecurityEvent(event, userId = null) {
  console.log(JSON.stringify({
    timestamp: new Date().toISOString(),
    event,
    userId,
  }));
}

function validateAuthInputs({ email, username, password }) {
  if (
    typeof email !== 'string' ||
    typeof username !== 'string' ||
    typeof password !== 'string'
  ) {
    return { error: 'Email, username, and password are required.' };
  }

  const normalizedEmail = email.trim().toLowerCase();
  const normalizedUsername = username.trim().toLowerCase();

  if (
    normalizedEmail.length > 254 ||
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail)
  ) {
    return { error: 'Enter a valid email address.' };
  }

  if (!/^[a-z0-9_]{3,30}$/.test(normalizedUsername)) {
    return { error: 'Username must contain 3–30 letters, numbers, or underscores.' };
  }

  if (
    password.length < 9 ||
    password.length > 128 ||
    !/[A-Z]/.test(password) ||
    !/[a-z]/.test(password) ||
    !/[^A-Za-z0-9\s]/.test(password)
  ) {
    return {
      error:
        'Password must contain 9–128 characters, an uppercase letter, ' +
        'a lowercase letter, and a special character.',
    };
  }

  return { normalizedEmail, normalizedUsername };
}

function validateStrongPasswordOnly(password) {
  if (
    typeof password !== 'string' ||
    password.length < 9 ||
    password.length > 128 ||
    !/[A-Z]/.test(password) ||
    !/[a-z]/.test(password) ||
    !/[^A-Za-z0-9\s]/.test(password)
  ) {
    return 'Password must contain 9–128 characters, an uppercase letter, a lowercase letter, and a special character.';
  }
  return null;
}

function buildSafeUsername(email) {
  let base = email
    .split('@')[0]
    .toLowerCase()
    .replace(/[^a-z0-9_]/g, '_')
    .replace(/_+/g, '_')
    .replace(/^_+|_+$/g, '');
  if (!base) base = 'buddy';
  const suffix = String(Math.floor(1000 + Math.random() * 9000));
  return `${base.slice(0, 25)}_${suffix}`;
}

async function findRegisteredEmailAccount(identifier) {
  const normalized = String(identifier || '').trim().toLowerCase();
  if (!normalized) {
    return { exists: false, authUser: null, adminRecord: null, legacyRole: null, legacyRecord: null };
  }

  const authUser = await dbGet(
    `SELECT id, email, username, role, status
     FROM auth_users
     WHERE LOWER(email) = ? OR LOWER(username) = ?`,
    [normalized, normalized]
  );
  const adminRecord = await dbGet(
    `SELECT id, name, username, email, role, status
     FROM admin_accounts
     WHERE LOWER(email) = ? OR LOWER(username) = ?`,
    [normalized, normalized]
  );

  if (authUser) {
    return {
      exists: true,
      authUser,
      adminRecord,
      legacyRole: authUser.role,
      legacyRecord: null,
    };
  }

  if (adminRecord) {
    return {
      exists: true,
      authUser: null,
      adminRecord,
      legacyRole: 'admin',
      legacyRecord: adminRecord,
    };
  }

  const orgApproved = await dbGet(
    `SELECT email, name, companyName FROM organizer_accounts WHERE LOWER(email) = ?`,
    [normalized]
  );
  if (orgApproved) {
    return { exists: true, authUser: null, adminRecord: null, legacyRole: 'organizer', legacyRecord: orgApproved };
  }

  const orgPending = await dbGet(
    `SELECT email, name, companyName FROM pending_organizer_accounts WHERE LOWER(email) = ?`,
    [normalized]
  );
  if (orgPending) {
    return { exists: true, authUser: null, adminRecord: null, legacyRole: 'organizer', legacyRecord: orgPending };
  }

  const visitor = await dbGet(
    `SELECT email, name, username FROM visitor_accounts WHERE LOWER(email) = ?`,
    [normalized]
  );
  if (visitor) {
    return { exists: true, authUser: null, adminRecord: null, legacyRole: 'visitor', legacyRecord: visitor };
  }

  return { exists: false, authUser: null, adminRecord: null, legacyRole: null, legacyRecord: null };
}

async function issueAuthSession(req, userId) {
  await new Promise((resolve, reject) => {
    req.session.regenerate((err) => (err ? reject(err) : resolve()));
  });
  req.session.userId = userId;
  await new Promise((resolve, reject) => {
    req.session.save((err) => (err ? reject(err) : resolve()));
  });

  const token = randomBytes(32).toString('hex');
  const expiresAt = Date.now() + SESSION_TTL_MS;
  await dbRun(
    `INSERT INTO auth_sessions (token, user_id, expires_at) VALUES (?, ?, ?)`,
    [token, userId, expiresAt]
  );
  logSecurityEvent('session_created', userId);
  return token;
}

function extractBearerToken(req) {
  const header = req.headers.authorization || '';
  if (typeof header === 'string' && header.startsWith('Bearer ')) {
    return header.slice(7).trim();
  }
  return null;
}

async function resolveAuthenticatedUser(req) {
  let userId = null;
  const bearerToken = extractBearerToken(req);

  if (bearerToken) {
    const sess = await dbGet(
      `SELECT user_id, expires_at FROM auth_sessions WHERE token = ?`,
      [bearerToken]
    );
    if (sess && Number(sess.expires_at) > Date.now()) {
      userId = sess.user_id;
    } else {
      if (sess) {
        await dbRun(`DELETE FROM auth_sessions WHERE token = ?`, [bearerToken]);
      }
      return null;
    }
  } else {
    userId = req.session?.userId || null;
  }

  if (!userId) return null;

  const user = await dbGet(
    `SELECT id, email, username, role, status FROM auth_users WHERE id = ?`,
    [userId]
  );
  if (!user || user.status !== 'active') return null;

  let adminProfile = null;
  if (user.role === 'admin') {
    const adminRow = await dbGet(
      `SELECT name, phone, address FROM admin_accounts WHERE id = ?`,
      [user.id]
    );
    if (adminRow) {
      adminProfile = {
        name: adminRow.name || user.username,
        phone: adminRow.phone || '+31 40 000 0000',
        address: adminRow.address || 'Fontys ICT, Eindhoven, Netherlands',
      };
    }
  }

  return {
    id: user.id,
    email: user.email,
    username: user.username,
    ...(adminProfile || {}),
    role: user.role,
  };
}

function requireRole(requiredRole) {
  return async (req, res, next) => {
    try {
      const user = await resolveAuthenticatedUser(req);
      if (!user) {
        return res.status(401).json({ error: 'You must be logged in.' });
      }
      if (user.role !== requiredRole) {
        return res.status(403).json({
          error: 'You do not have permission to perform this action.',
        });
      }
      req.authUser = user;
      next();
    } catch (_) {
      return res.status(500).json({ error: 'Access could not be checked.' });
    }
  };
}

const OTP_TTL_MS = 10 * 60 * 1000;
const OTP_VERIFIED_GRACE_MS = 30 * 60 * 1000;
const OTP_RESEND_COOLDOWN_MS = 30 * 1000;
const OTP_MAX_ATTEMPTS = 5;

function hashVerificationCode(email, purpose, code) {
  return createHash('sha256')
    .update(`${String(email).trim().toLowerCase()}:${purpose}:${String(code).trim()}`)
    .digest('hex');
}

function hashesMatchConstantTime(expectedHex, storedHex) {
  if (
    typeof expectedHex !== 'string' ||
    typeof storedHex !== 'string' ||
    expectedHex.length !== storedHex.length
  ) {
    return false;
  }
  return timingSafeEqual(
    Buffer.from(expectedHex, 'hex'),
    Buffer.from(storedHex, 'hex')
  );
}

async function createAndSendVerificationCode(email, purpose) {
  const normalizedEmail = String(email).trim().toLowerCase();
  const latest = await dbGet(
    `SELECT created_at FROM email_verification_codes
     WHERE LOWER(email) = ? AND purpose = ?
     ORDER BY created_at DESC LIMIT 1`,
    [normalizedEmail, purpose]
  );
  const now = Date.now();
  if (latest && now - Number(latest.created_at) < OTP_RESEND_COOLDOWN_MS) {
    const waitSec = Math.max(
      1,
      Math.ceil((OTP_RESEND_COOLDOWN_MS - (now - Number(latest.created_at))) / 1000)
    );
    return {
      ok: false,
      status: 429,
      error: `Please wait ${waitSec}s before requesting another code.`,
    };
  }

  await dbRun(
    `UPDATE email_verification_codes
     SET used = 1
     WHERE LOWER(email) = ? AND purpose = ? AND used = 0`,
    [normalizedEmail, purpose]
  );

  const code = String(randomInt(100000, 1000000));
  const id = randomUUID();
  const codeHash = hashVerificationCode(normalizedEmail, purpose, code);
  await dbRun(
    `INSERT INTO email_verification_codes
     (id, email, purpose, code_hash, attempts, expires_at, verified_at, used, created_at)
     VALUES (?, ?, ?, ?, 0, ?, NULL, 0, ?)`,
    [id, normalizedEmail, purpose, codeHash, now + OTP_TTL_MS, now]
  );

  try {
    await sendAuthCodeEmail({ to: normalizedEmail, code, purpose });
  } catch (err) {
    await dbRun(`UPDATE email_verification_codes SET used = 1 WHERE id = ?`, [id]);
    console.error('Failed to send auth code email:', err.message || err.code || 'UNKNOWN');
    return {
      ok: false,
      status: 502,
      error: 'Could not send verification email right now. Please try again in a moment.',
    };
  }

  return { ok: true };
}

async function verifyStoredCode(email, purpose, inputCode, { consume = true } = {}) {
  const normalizedEmail = String(email).trim().toLowerCase();
  const cleanCode = typeof inputCode === 'string' ? inputCode.trim() : '';
  if (!/^\d{6}$/.test(cleanCode)) {
    return {
      ok: false,
      status: 400,
      error: 'Please enter the 6-digit code sent to your email.',
    };
  }

  const row = await dbGet(
    `SELECT * FROM email_verification_codes
     WHERE LOWER(email) = ? AND purpose = ? AND used = 0
     ORDER BY created_at DESC LIMIT 1`,
    [normalizedEmail, purpose]
  );
  const now = Date.now();
  if (!row || Number(row.expires_at) < now) {
    return {
      ok: false,
      status: 400,
      error: 'Verification code expired or not found. Please request a new code.',
    };
  }

  const attempts = Number(row.attempts || 0);
  if (attempts >= OTP_MAX_ATTEMPTS) {
    await dbRun(`UPDATE email_verification_codes SET used = 1 WHERE id = ?`, [row.id]);
    return {
      ok: false,
      status: 429,
      error: 'Too many invalid attempts. Please request a new verification code.',
    };
  }

  const expectedHash = hashVerificationCode(normalizedEmail, purpose, cleanCode);
  if (!hashesMatchConstantTime(expectedHash, row.code_hash)) {
    const nextAttempts = attempts + 1;
    await dbRun(
      `UPDATE email_verification_codes
       SET attempts = ?, used = ?
       WHERE id = ?`,
      [nextAttempts, nextAttempts >= OTP_MAX_ATTEMPTS ? 1 : 0, row.id]
    );
    return {
      ok: false,
      status: 400,
      error: 'Invalid verification code. Please check your email and try again.',
    };
  }

  if (consume) {
    await dbRun(
      `UPDATE email_verification_codes SET used = 1, verified_at = ? WHERE id = ?`,
      [now, row.id]
    );
  } else {
    await dbRun(
      `UPDATE email_verification_codes SET verified_at = ?, expires_at = ? WHERE id = ?`,
      [now, now + OTP_VERIFIED_GRACE_MS, row.id]
    );
  }

  return { ok: true };
}

async function consumeOrVerifySignupCode(email, inputCode) {
  const normalizedEmail = String(email).trim().toLowerCase();
  const cleanCode = typeof inputCode === 'string' ? inputCode.trim() : '';
  const now = Date.now();

  if (cleanCode) {
    const check = await verifyStoredCode(normalizedEmail, 'signup', cleanCode, {
      consume: true,
    });
    if (check.ok) return check;
  }

  const preVerified = await dbGet(
    `SELECT * FROM email_verification_codes
     WHERE LOWER(email) = ? AND purpose = 'signup' AND used = 0 AND verified_at IS NOT NULL
     ORDER BY verified_at DESC LIMIT 1`,
    [normalizedEmail]
  );
  if (preVerified && Number(preVerified.expires_at) >= now) {
    await dbRun(`UPDATE email_verification_codes SET used = 1 WHERE id = ?`, [
      preVerified.id,
    ]);
    return { ok: true };
  }

  return {
    ok: false,
    status: 400,
    error: 'Please enter and verify the 6-digit code sent to your email.',
  };
}

// Check whether an email is already registered in any account table
app.post('/api/auth/check-email', async (req, res) => {
  const { email } = req.body || {};
  if (typeof email !== 'string') {
    return res.status(400).json({ error: 'Enter a valid email address.' });
  }
  const normalizedEmail = email.trim().toLowerCase();
  if (
    !normalizedEmail ||
    normalizedEmail.length > 254 ||
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail)
  ) {
    return res.status(400).json({ error: 'Enter a valid email address.' });
  }

  try {
    await ensureDbInitialized();
    const found = await findRegisteredEmailAccount(normalizedEmail);
    return res.status(200).json({ registered: found.exists });
  } catch (error) {
    console.error('Check email failed:', error.code || 'UNKNOWN');
    return res.status(500).json({ error: 'Could not check email availability.' });
  }
});

// Send 6-digit signup email verification code
app.post('/api/auth/send-verification-code', async (req, res) => {
  const { email, expectOrganizer } = req.body || {};
  if (typeof email !== 'string') {
    return res.status(400).json({ error: 'Enter a valid email address.' });
  }
  const normalizedEmail = email.trim().toLowerCase();
  if (
    !normalizedEmail ||
    normalizedEmail.length > 254 ||
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail)
  ) {
    return res.status(400).json({ error: 'Enter a valid email address.' });
  }

  try {
    await ensureDbInitialized();
    const found = await findRegisteredEmailAccount(normalizedEmail);
    if (found.exists) {
      if (expectOrganizer === true && found.legacyRole === 'visitor') {
        return res.status(409).json({
          error: 'This email is already registered as a Visitor. Please use a separate business email for your Organizer account.',
        });
      }
      if (expectOrganizer === false && found.legacyRole === 'organizer') {
        return res.status(409).json({
          error: 'This email is already registered as an Organizer. Switch to ORGANIZER above to log in, or use another email for a Visitor account.',
        });
      }
      return res.status(409).json({
        error: 'This account is already registered. Please log in instead.',
      });
    }

    const sent = await createAndSendVerificationCode(normalizedEmail, 'signup');
    if (!sent.ok) {
      return res.status(sent.status).json({ error: sent.error });
    }
    logSecurityEvent('signup_verification_sent');
    return res.status(200).json({
      message: `Verification code sent to ${normalizedEmail}.`,
    });
  } catch (error) {
    console.error('Send verification code failed:', error.code || error.message || 'UNKNOWN');
    return res.status(500).json({ error: 'Could not send verification email.' });
  }
});

// Verify 6-digit signup email code (keeps slot verified for 30 minutes to finish multi-step signup)
app.post('/api/auth/verify-email-code', async (req, res) => {
  const { email, code } = req.body || {};
  if (typeof email !== 'string' || typeof code !== 'string') {
    return res.status(400).json({ error: 'Email and 6-digit code are required.' });
  }
  const normalizedEmail = email.trim().toLowerCase();
  if (
    !normalizedEmail ||
    normalizedEmail.length > 254 ||
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail)
  ) {
    return res.status(400).json({ error: 'Enter a valid email address.' });
  }

  try {
    await ensureDbInitialized();
    const check = await verifyStoredCode(normalizedEmail, 'signup', code, {
      consume: false,
    });
    if (!check.ok) {
      return res.status(check.status).json({ error: check.error });
    }
    return res.status(200).json({
      verified: true,
      message: 'Email verified successfully!',
    });
  } catch (error) {
    console.error('Verify email code failed:', error.code || error.message || 'UNKNOWN');
    return res.status(500).json({ error: 'Could not verify code.' });
  }
});

// Visitor Registration
app.post('/api/auth/register', async (req, res) => {
  const {
    email,
    username,
    password,
    role,
    verificationCode,
    name,
    acceptedPrivacyVersion,
    acceptedTermsVersion,
  } = req.body || {};

  if (role !== undefined) {
    return res.status(400).json({
      error: 'You cannot choose an account role during registration.',
    });
  }

  const validation = validateAuthInputs({ email, username, password });
  if (validation.error) {
    return res.status(400).json({ error: validation.error });
  }

  const { normalizedEmail, normalizedUsername } = validation;

  try {
    await ensureDbInitialized();
    const existing = await findRegisteredEmailAccount(normalizedEmail);
    if (existing.exists) {
      if (existing.legacyRole === 'organizer') {
        return res.status(409).json({
          error: 'This email is already registered as an Organizer. Switch to ORGANIZER above to log in, or use another email for a Visitor account.',
        });
      }
      return res.status(409).json({
        error: 'An account with that email already exists. Please log in instead.',
      });
    }
    const codeCheck = await consumeOrVerifySignupCode(
      normalizedEmail,
      verificationCode
    );
    if (!codeCheck.ok) {
      return res.status(codeCheck.status).json({ error: codeCheck.error });
    }

    const passwordHash = await argon2.hash(password, ARGON2_OPTIONS);
    const userId = randomUUID();
    const consentAt = new Date().toISOString();
    const privacyVer = typeof acceptedPrivacyVersion === 'string' && acceptedPrivacyVersion.trim()
      ? acceptedPrivacyVersion.trim().slice(0, 32)
      : '2026-11-22';
    const termsVer = typeof acceptedTermsVersion === 'string' && acceptedTermsVersion.trim()
      ? acceptedTermsVersion.trim().slice(0, 32)
      : '2026-11-22';

    await dbRun(
      `INSERT INTO auth_users (id, email, username, password_hash, role, status, accepted_privacy_version, accepted_terms_version, accepted_terms_at)
       VALUES (?, ?, ?, ?, 'visitor', 'active', ?, ?, ?)`,
      [userId, normalizedEmail, normalizedUsername, passwordHash, privacyVer, termsVer, consentAt]
    );

    const displayName =
      typeof name === 'string' && name.trim() ? name.trim() : '';

    await dbRun(
      `INSERT OR REPLACE INTO visitor_accounts (email, name, username, authMethod, phone, address)
       VALUES (?, ?, ?, 'Email & Password (Argon2id)', '', '')`,
      [normalizedEmail, displayName, `@${normalizedUsername}`]
    );

    const token = await issueAuthSession(req, userId);
    logSecurityEvent('visitor_registered', userId);

    return res.status(201).json({
      message: 'Account created.',
      token,
      user: {
        id: userId,
        email: normalizedEmail,
        username: normalizedUsername,
        role: 'visitor',
      },
    });
  } catch (error) {
    if (String(error.message).includes('UNIQUE constraint failed')) {
      return res.status(409).json({
        error: 'An account with that email or username already exists.',
      });
    }
    console.error('Registration failed:', error.code || error.message || 'UNKNOWN');
    return res.status(500).json({ error: 'Account could not be created.' });
  }
});

// Organizer Registration (Argon2id auth + KVK/Govt ID staging)
app.post('/api/auth/register-organizer', async (req, res) => {
  const {
    email,
    username,
    password,
    verificationCode,
    name,
    companyName,
    kvkNumber,
    vatNumber,
    phone,
    businessAddress,
    govIdType,
    govIdNumber,
    acceptedPrivacyVersion,
    acceptedTermsVersion,
  } = req.body || {};

  const validation = validateAuthInputs({ email, username, password });
  if (validation.error) {
    return res.status(400).json({ error: validation.error });
  }

  const { normalizedEmail, normalizedUsername } = validation;

  try {
    await ensureDbInitialized();
    const existing = await findRegisteredEmailAccount(normalizedEmail);
    if (existing.exists) {
      if (existing.legacyRole === 'visitor') {
        return res.status(409).json({
          error: 'This email is already registered as a Visitor. Please use a separate business email for your Organizer account.',
        });
      }
      if (existing.legacyRole === 'organizer') {
        return res.status(409).json({
          error: 'An Organizer account with this email already exists. Please log in instead.',
        });
      }
      return res.status(409).json({
        error: 'An account with that email already exists.',
      });
    }
    const codeCheck = await consumeOrVerifySignupCode(
      normalizedEmail,
      verificationCode
    );
    if (!codeCheck.ok) {
      return res.status(codeCheck.status).json({ error: codeCheck.error });
    }

    const passwordHash = await argon2.hash(password, ARGON2_OPTIONS);
    const userId = randomUUID();
    const consentAt = new Date().toISOString();
    const privacyVer = typeof acceptedPrivacyVersion === 'string' && acceptedPrivacyVersion.trim()
      ? acceptedPrivacyVersion.trim().slice(0, 32)
      : '2026-11-22';
    const termsVer = typeof acceptedTermsVersion === 'string' && acceptedTermsVersion.trim()
      ? acceptedTermsVersion.trim().slice(0, 32)
      : '2026-12-06';

    await dbRun(
      `INSERT INTO auth_users (id, email, username, password_hash, role, status, accepted_privacy_version, accepted_terms_version, accepted_terms_at)
       VALUES (?, ?, ?, ?, 'organizer', 'active', ?, ?, ?)`,
      [userId, normalizedEmail, normalizedUsername, passwordHash, privacyVer, termsVer, consentAt]
    );

    await dbRun('DELETE FROM organizer_accounts WHERE LOWER(email) = LOWER(?)', [normalizedEmail]);
    await dbRun('DELETE FROM pending_organizer_accounts WHERE LOWER(email) = LOWER(?)', [normalizedEmail]);
    await dbRun(
      `INSERT OR REPLACE INTO pending_organizer_accounts
       (email, name, companyName, kvkNumber, vatNumber, phone, businessAddress, govIdType, govIdNumber, status)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 'Pending Approval')`,
      [
        normalizedEmail,
        name || companyName || normalizedUsername,
        companyName || name || normalizedUsername,
        kvkNumber || 'PENDING',
        vatNumber || '',
        phone || 'N/A',
        businessAddress || 'Netherlands',
        govIdType || 'Dutch / EU Passport',
        govIdNumber || 'N/A',
      ]
    );

    const token = await issueAuthSession(req, userId);
    logSecurityEvent('organizer_registered', userId);

    return res.status(201).json({
      message: 'Organizer account created.',
      token,
      user: {
        id: userId,
        email: normalizedEmail,
        username: normalizedUsername,
        role: 'organizer',
      },
    });
  } catch (error) {
    if (String(error.message).includes('UNIQUE constraint failed')) {
      return res.status(409).json({
        error: 'An account with that email or username already exists.',
      });
    }
    console.error('Organizer registration failed:', error.code || error.message || 'UNKNOWN');
    return res.status(500).json({ error: 'Organizer account could not be created.' });
  }
});

async function verifyLoginCredentials(normalizedIdentifier, password, loginError) {
  const MAX_FAILURES = 5;
  const FAILURE_WINDOW_MS = 15 * 60 * 1000;
  const LOCKOUT_MS = 15 * 60 * 1000;

  const user = await dbGet(
    `SELECT id, email, username, password_hash, role, status,
            failed_login_count, failed_login_window_start, locked_until
     FROM auth_users
     WHERE LOWER(email) = ? OR LOWER(username) = ?`,
    [normalizedIdentifier, normalizedIdentifier]
  );

  const now = Date.now();
  if (!user) {
    logSecurityEvent('credential_check_failed');
    return { status: 401, error: loginError };
  }

  const lockedUntil = Number(user.locked_until || 0);
  if (lockedUntil > now) {
    logSecurityEvent('login_blocked_locked_account', user.id);
    return { status: 401, error: loginError };
  }

  if (user.status !== 'active') {
    logSecurityEvent('credential_check_failed', user.id);
    return { status: 401, error: loginError };
  }

  const passwordMatches = await argon2.verify(user.password_hash, password);
  if (!passwordMatches) {
    const previousWindowStart = Number(user.failed_login_window_start || 0);
    const lockoutExpired = lockedUntil > 0 && lockedUntil <= now;
    const windowExpired =
      previousWindowStart === 0 ||
      now - previousWindowStart >= FAILURE_WINDOW_MS;
    const startNewWindow = lockoutExpired || windowExpired;

    const failureCount = startNewWindow
      ? 1
      : Number(user.failed_login_count || 0) + 1;
    const windowStart = startNewWindow ? now : previousWindowStart;
    const newLockedUntil =
      failureCount >= MAX_FAILURES ? now + LOCKOUT_MS : null;

    await dbRun(
      `UPDATE auth_users
       SET failed_login_count = ?,
           failed_login_window_start = ?,
           locked_until = ?
       WHERE id = ?`,
      [failureCount, windowStart, newLockedUntil, user.id]
    );

    logSecurityEvent('credential_check_failed', user.id);
    if (newLockedUntil !== null) {
      logSecurityEvent('account_temporarily_locked', user.id);
    }
    return { status: 401, error: loginError };
  }

  await dbRun(
    `UPDATE auth_users
     SET failed_login_count = 0,
         failed_login_window_start = NULL,
         locked_until = NULL
     WHERE id = ?`,
    [user.id]
  );

  let adminProfile = null;
  if (user.role === 'admin') {
    const adminRow = await dbGet(
      `SELECT name, phone, address FROM admin_accounts WHERE id = ?`,
      [user.id]
    );
    if (adminRow) {
      adminProfile = {
        name: adminRow.name || user.username,
        phone: adminRow.phone || '+31 40 000 0000',
        address: adminRow.address || 'Fontys ICT, Eindhoven, Netherlands',
      };
    }
  }

  return { status: 200, user, adminProfile };
}

// Login (Argon2id + 5-attempt 15-min lockout protection; accepts email or username)
// Google OAuth Sign-In (verifies Google ID token from iOS / Android)
const ALLOWED_GOOGLE_CLIENT_IDS = new Set([
  '999543167097-j76lfn6kirc5hjgr4mocgs5gm9shpi3v.apps.googleusercontent.com', // iOS
  '999543167097-c6vkehn6qtdm76br4uap9m3eals6tfh2.apps.googleusercontent.com', // Android
  ...(process.env.GOOGLE_CLIENT_IDS ? process.env.GOOGLE_CLIENT_IDS.split(',').map(s => s.trim()) : []),
]);

app.post('/api/auth/google', async (req, res) => {
  try {
    await ensureDbInitialized();
    const idToken = String(req.body?.idToken || '').trim();
    const accessToken = String(req.body?.accessToken || '').trim();
    if (!idToken && !accessToken) {
      return res.status(400).json({ error: 'Google token is required.' });
    }

    let info = {};
    if (idToken) {
      const verifyRes = await fetch(
        `https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(idToken)}`,
        { signal: AbortSignal.timeout(10000) }
      );
      info = await verifyRes.json().catch(() => ({}));
      const emailVerified = info.email_verified === 'true' || info.email_verified === true;
      if (!verifyRes.ok || !info.email || !emailVerified) {
        return res.status(401).json({ error: 'Invalid or unverified Google token.' });
      }
      if (!ALLOWED_GOOGLE_CLIENT_IDS.has(String(info.aud || ''))) {
        return res.status(401).json({ error: 'Google token audience mismatch.' });
      }
    } else {
      // Android without Web serverClientId returns a Google OAuth accessToken
      const [tokenRes, userRes] = await Promise.all([
        fetch(
          `https://oauth2.googleapis.com/tokeninfo?access_token=${encodeURIComponent(accessToken)}`,
          { signal: AbortSignal.timeout(10000) }
        ),
        fetch('https://www.googleapis.com/oauth2/v3/userinfo', {
          headers: { Authorization: `Bearer ${accessToken}` },
          signal: AbortSignal.timeout(10000),
        }),
      ]);
      const tokenInfo = await tokenRes.json().catch(() => ({}));
      const userInfo = await userRes.json().catch(() => ({}));
      const aud = String(tokenInfo.aud || tokenInfo.azp || '');
      if (!tokenRes.ok || !ALLOWED_GOOGLE_CLIENT_IDS.has(aud)) {
        return res.status(401).json({ error: 'Invalid Google access token or audience mismatch.' });
      }
      const emailVerified = userInfo.email_verified === true || userInfo.email_verified === 'true';
      if (!userRes.ok || !userInfo.email || !emailVerified) {
        return res.status(401).json({ error: 'Could not verify Google account profile.' });
      }
      info = userInfo;
    }

    const email = String(info.email).trim().toLowerCase();
    const displayName = String(info.name || email.split('@')[0]).trim();
    const pictureUrl = typeof info.picture === 'string' && info.picture.startsWith('https://')
      ? info.picture
      : null;
    const expectOrganizer = req.body?.expectOrganizer === true;

    let user = await dbGet('SELECT * FROM auth_users WHERE LOWER(email) = LOWER(?)', [email]);

    // Strict 1-email-1-role RBAC enforcement for Google Sign-In:
    // - Organizers must NEVER bypass KVK/Govt ID registration via Google, and Visitor emails cannot log in as Organizers.
    // - Organizer emails cannot log in on the Visitor tab.
    if (expectOrganizer) {
      if (!user) {
        return res.status(404).json({
          error: 'No Organizer account found for this Google email. Tap "Create account" below to submit your KVK & business details.',
        });
      }
      if (user.role === 'visitor') {
        return res.status(403).json({
          error: 'This Google email is registered as a Visitor. Please use a separate business email for an Organizer account.',
        });
      }
      if (!user.id || String(user.id).trim() === '') {
        const repairedId = randomUUID();
        await dbRun(
          'UPDATE auth_users SET id = ? WHERE LOWER(email) = LOWER(?)',
          [repairedId, email]
        );
        user = await dbGet('SELECT * FROM auth_users WHERE id = ?', [repairedId]);
      }
      if (user.status !== 'active') {
        return res.status(403).json({ error: 'This account is currently disabled.' });
      }
      const approvedOrg = await dbGet(
        'SELECT * FROM organizer_accounts WHERE LOWER(email) = LOWER(?)',
        [email]
      );
      const pendingOrg = approvedOrg
        ? null
        : await dbGet(
            'SELECT * FROM pending_organizer_accounts WHERE LOWER(email) = LOWER(?)',
            [email]
          );
      if (user.role === 'organizer' && !approvedOrg && !pendingOrg) {
        return res.status(404).json({
          error: 'No active Organizer application found for this email. Tap "Create account" below to apply.',
        });
      }
      const orgRow = approvedOrg || pendingOrg;
      const token = await issueAuthSession(req, user.id);
      return res.json({
        token,
        user: {
          id: user.id,
          email: user.email,
          username: user.username ? `@${user.username}` : '',
          name: (orgRow?.companyName || orgRow?.name || displayName),
          avatarBase64: null,
          moodIcon: '',
          moodLabel: '',
          role: user.role,
          status: user.status,
          isApprovedOrganizer: Boolean(approvedOrg),
        },
      });
    }

    // Visitor tab: block Organizer accounts from logging in as Visitors
    if (user && user.role === 'organizer') {
      return res.status(403).json({
        error: 'This email is registered as an Organizer. Switch to ORGANIZER above to log in.',
      });
    }

    // First-time Google Sign-In GDPR Article 6(1)(a) gate:
    // Never create a brand-new account row until the user explicitly ticks Privacy Notice + Terms.
    // Returning users (already in auth_users) bypass this completely for 1-tap login!
    const acceptedConsent = req.body?.acceptedConsent === true;
    if (!user && !acceptedConsent) {
      return res.status(200).json({
        needsConsent: true,
        email,
        name: displayName,
      });
    }

    const existingVisitorBefore = await dbGet(
      'SELECT email, name, username, avatarBase64, moodIcon, moodLabel FROM visitor_accounts WHERE LOWER(email) = LOWER(?)',
      [email]
    );

    // Only download Google avatar if the user doesn't already have one (short 1.5s cap so login stays snappy)
    let fetchedAvatarBase64 = null;
    if (pictureUrl && !existingVisitorBefore?.avatarBase64) {
      try {
        const picRes = await fetch(pictureUrl, { signal: AbortSignal.timeout(1500) });
        if (picRes.ok) {
          const buf = Buffer.from(await picRes.arrayBuffer());
          if (buf.length > 0 && buf.length < 1024 * 1024) {
            fetchedAvatarBase64 = buf.toString('base64');
          }
        }
      } catch (_) {}
    }

    const nowIso = new Date().toISOString();

    if (!user) {
      const userId = randomUUID();
      const baseHandle = email
        .split('@')[0]
        .toLowerCase()
        .replace(/[^a-z0-9_]/g, '_')
        .replace(/_+/g, '_')
        .replace(/^_|_$/g, '')
        .slice(0, 20) || 'buddy';
      let username = `${baseHandle}_${Math.floor(1000 + Math.random() * 9000)}`;
      for (let attempt = 0; attempt < 5; attempt++) {
        const taken = await dbGet(
          'SELECT 1 FROM auth_users WHERE LOWER(username) = LOWER(?)',
          [username]
        );
        if (!taken) break;
        username = `${baseHandle}_${Math.floor(1000 + Math.random() * 9000)}`;
      }
      const randomPassHash = await argon2.hash(
        randomBytes(24).toString('hex'),
        ARGON2_OPTIONS
      );
      const privacyVer = typeof req.body?.acceptedPrivacyVersion === 'string' && req.body.acceptedPrivacyVersion.trim()
        ? req.body.acceptedPrivacyVersion.trim().slice(0, 32)
        : '2026-11-22';
      const termsVer = typeof req.body?.acceptedTermsVersion === 'string' && req.body.acceptedTermsVersion.trim()
        ? req.body.acceptedTermsVersion.trim().slice(0, 32)
        : '2026-11-22';
      await dbRun(
        `INSERT INTO auth_users (id, email, username, password_hash, role, status, accepted_privacy_version, accepted_terms_version, accepted_terms_at, created_at)
         VALUES (?, ?, ?, ?, 'visitor', 'active', ?, ?, ?, ?)`,
        [userId, email, username, randomPassHash, privacyVer, termsVer, nowIso, nowIso]
      );
      user = await dbGet('SELECT * FROM auth_users WHERE id = ?', [userId]);
      await dbRun(
        `INSERT OR IGNORE INTO visitor_accounts (email, name, username, authMethod, phone, address, avatarBase64, moodIcon, moodLabel, createdAt)
         VALUES (?, ?, ?, 'Google', '', '', ?, '', '', ?)`,
        [email, displayName, `@${username}`, fetchedAvatarBase64, nowIso]
      );
    } else {
      // Repair any legacy/partial row missing a UUID id
      if (!user.id || String(user.id).trim() === '') {
        const repairedId = randomUUID();
        await dbRun(
          'UPDATE auth_users SET id = ? WHERE LOWER(email) = LOWER(?)',
          [repairedId, email]
        );
        user = await dbGet('SELECT * FROM auth_users WHERE id = ?', [repairedId]);
      }
      if (user.status !== 'active') {
        return res.status(403).json({ error: 'This account is currently disabled.' });
      }
      const existingVisitor = await dbGet(
        'SELECT email, name, username, avatarBase64, moodIcon, moodLabel FROM visitor_accounts WHERE LOWER(email) = LOWER(?)',
        [email]
      );
      if (!existingVisitor) {
        await dbRun(
          `INSERT INTO visitor_accounts (email, name, username, authMethod, phone, address, avatarBase64, moodIcon, moodLabel, createdAt)
           VALUES (?, ?, ?, 'Google', '', '', ?, '', '', ?)`,
          [email, displayName, user.username ? `@${user.username}` : '@visitor', fetchedAvatarBase64, nowIso]
        );
      } else if (fetchedAvatarBase64 && !existingVisitor.avatarBase64) {
        await dbRun(
          'UPDATE visitor_accounts SET avatarBase64 = ? WHERE LOWER(email) = LOWER(?)',
          [fetchedAvatarBase64, email]
        );
      }
    }

    const visitorRow = await dbGet(
      'SELECT name, username, avatarBase64, moodIcon, moodLabel FROM visitor_accounts WHERE LOWER(email) = LOWER(?)',
      [email]
    );
    const token = await issueAuthSession(req, user.id);
    return res.json({
      token,
      user: {
        id: user.id,
        email: user.email,
        username: visitorRow?.username || (user.username ? `@${user.username}` : ''),
        name: (visitorRow?.name && visitorRow.name.trim()) ? visitorRow.name.trim() : displayName,
        avatarBase64: visitorRow?.avatarBase64 || fetchedAvatarBase64 || null,
        moodIcon: visitorRow?.moodIcon || '',
        moodLabel: visitorRow?.moodLabel || '',
        role: user.role,
        status: user.status,
      },
    });
  } catch (err) {
    console.error('[POST /api/auth/google] error:', err);
    return res.status(500).json({ error: err.message });
  }
});

app.post('/api/auth/login', async (req, res) => {
  const loginError = 'Incorrect email or password.';
  const { identifier, email, password } = req.body || {};
  const rawIdentifier =
    typeof identifier === 'string' && identifier.trim() ? identifier : email;

  if (typeof rawIdentifier !== 'string' || typeof password !== 'string') {
    return res.status(400).json({ error: 'Email and password are required.' });
  }

  const normalizedIdentifier = rawIdentifier.trim().toLowerCase();
  if (
    !normalizedIdentifier ||
    normalizedIdentifier.length > 254 ||
    !password ||
    password.length > 128
  ) {
    return res.status(400).json({ error: 'Invalid login input.' });
  }

  try {
    await ensureDbInitialized();
    const check = await verifyLoginCredentials(
      normalizedIdentifier,
      password,
      loginError
    );
    if (check.error) {
      return res.status(check.status).json({ error: check.error });
    }

    const { user, adminProfile } = check;
    logSecurityEvent('credential_check_succeeded', user.id);
    const token = await issueAuthSession(req, user.id);

    return res.status(200).json({
      message: 'Logged in.',
      token,
      user: {
        id: user.id,
        email: user.email,
        username: user.username,
        ...(adminProfile || {}),
        role: user.role,
      },
    });
  } catch (error) {
    console.error('Login failed:', error.code || error.message || 'UNKNOWN');
    return res.status(500).json({ error: 'Login could not be completed.' });
  }
});

// Admin Login (Argon2id + 5-attempt lockout + multi-device concurrent tokens)
app.post('/api/auth/admin/login', async (req, res) => {
  const loginError = 'Incorrect username/email or password.';
  const { identifier, email, password } = req.body || {};
  const rawIdentifier =
    typeof identifier === 'string' && identifier.trim() ? identifier : email;

  if (typeof rawIdentifier !== 'string' || typeof password !== 'string') {
    return res
      .status(400)
      .json({ error: 'Username or email and password are required.' });
  }

  const normalizedIdentifier = rawIdentifier.trim().toLowerCase();
  if (
    !normalizedIdentifier ||
    normalizedIdentifier.length > 254 ||
    !password ||
    password.length > 128
  ) {
    return res.status(400).json({ error: 'Invalid login input.' });
  }

  try {
    await ensureDbInitialized();
    const check = await verifyLoginCredentials(
      normalizedIdentifier,
      password,
      loginError
    );
    if (check.error) {
      return res.status(check.status).json({ error: check.error });
    }

    const { user, adminProfile } = check;
    if (user.role !== 'admin') {
      logSecurityEvent('admin_login_denied_non_admin', user.id);
      return res.status(403).json({
        error: 'Admin access required. Please log in with an administrator account.',
      });
    }

    logSecurityEvent('admin_login_succeeded', user.id);
    const token = await issueAuthSession(req, user.id);

    return res.status(200).json({
      message: 'Admin logged in.',
      token,
      user: {
        id: user.id,
        name: adminProfile?.name || user.username,
        email: user.email,
        username: user.username,
        phone: adminProfile?.phone || '+31 40 000 0000',
        address: adminProfile?.address || 'Fontys ICT, Eindhoven, Netherlands',
        role: 'admin',
      },
    });
  } catch (error) {
    console.error('Admin login failed:', error.code || error.message || 'UNKNOWN');
    return res.status(500).json({ error: 'Admin login could not be completed.' });
  }
});

// Update Logged-in Admin Profile Details
app.put('/api/auth/admin/profile', requireRole('admin'), async (req, res) => {
  const { name, phone, address } = req.body || {};
  const cleanName =
    typeof name === 'string' && name.trim()
      ? name.trim().slice(0, 80)
      : req.authUser.name || req.authUser.username;
  const cleanPhone =
    typeof phone === 'string'
      ? phone.trim().slice(0, 40)
      : req.authUser.phone || '+31 40 000 0000';
  const cleanAddress =
    typeof address === 'string'
      ? address.trim().slice(0, 120)
      : req.authUser.address || 'Fontys ICT, Eindhoven, Netherlands';

  try {
    await dbRun(
      `UPDATE admin_accounts
       SET name = ?, phone = ?, address = ?
       WHERE id = ?`,
      [cleanName, cleanPhone, cleanAddress, req.authUser.id]
    );
    logSecurityEvent('admin_profile_updated', req.authUser.id);
    return res.status(200).json({
      message: 'Admin profile updated.',
      user: {
        id: req.authUser.id,
        name: cleanName,
        username: req.authUser.username,
        email: req.authUser.email,
        phone: cleanPhone,
        address: cleanAddress,
        role: 'admin',
      },
    });
  } catch (error) {
    console.error('Admin profile update failed:', error.code || error.message || 'UNKNOWN');
    return res.status(500).json({ error: 'Could not update admin profile.' });
  }
});

// List Admins (Protected by Admin RBAC, never exposes password hashes)
app.get('/api/admins', requireRole('admin'), async (req, res) => {
  try {
    const rows = await dbAll(
      `SELECT id, name, username, email, role, status, createdAt
       FROM admin_accounts
       ORDER BY name ASC`
    );
    res.json(rows);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Check Current Session
app.get('/api/auth/me', async (req, res) => {
  try {
    await ensureDbInitialized();
    const user = await resolveAuthenticatedUser(req);
    if (!user) {
      res.clearCookie('fb.sid', sessionCookieOptions);
      return res.status(401).json({ error: 'You are not logged in.' });
    }
    return res.status(200).json({ user });
  } catch (error) {
    console.error('Session check failed:', error.code || 'UNKNOWN');
    return res.status(500).json({ error: 'Session could not be checked.' });
  }
});

// Logout
app.post('/api/auth/logout', async (req, res) => {
  const bearerToken = extractBearerToken(req);
  const userId = req.session?.userId || null;

  try {
    if (bearerToken) {
      await ensureDbInitialized();
      await dbRun(`DELETE FROM auth_sessions WHERE token = ?`, [bearerToken]);
    }
  } catch (_) {}

  req.session.destroy((error) => {
    if (error) {
      return res.status(500).json({ error: 'Logout could not be completed.' });
    }
    res.clearCookie('fb.sid', sessionCookieOptions);
    if (userId) logSecurityEvent('logout', userId);
    return res.status(200).json({ message: 'Logged out.' });
  });
});

// Forgot Password: Check auth_users, admin_accounts & legacy tables and email a 6-digit reset code
app.post('/api/auth/forgot-password', async (req, res) => {
  const { email, identifier } = req.body || {};
  const rawInput =
    typeof identifier === 'string' && identifier.trim() ? identifier : email;
  if (typeof rawInput !== 'string') {
    return res.status(400).json({ error: 'Enter a valid email address or username.' });
  }
  const normalizedInput = rawInput.trim().toLowerCase();
  const looksLikeUsername = /^[a-z0-9_]{3,30}$/.test(normalizedInput);
  const looksLikeEmail =
    normalizedInput.length <= 254 &&
    /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedInput);

  if (!normalizedInput || (!looksLikeEmail && !looksLikeUsername)) {
    return res.status(400).json({ error: 'Enter a valid email address or username.' });
  }

  try {
    await ensureDbInitialized();
    const found = await findRegisteredEmailAccount(normalizedInput);
    if (!found.exists) {
      logSecurityEvent('password_reset_unknown_email');
      return res.status(404).json({
        error: 'The email is not registered with us.',
      });
    }

    const targetEmail = (
      found.authUser?.email ||
      found.adminRecord?.email ||
      normalizedInput
    )
      .trim()
      .toLowerCase();

    const sent = await createAndSendVerificationCode(targetEmail, 'password_reset');
    if (!sent.ok) {
      return res.status(sent.status).json({ error: sent.error });
    }

    logSecurityEvent('password_reset_requested', found.authUser?.id || found.adminRecord?.id || null);
    return res.status(200).json({
      message: `A 6-digit reset code has been sent to ${targetEmail}.`,
    });
  } catch (error) {
    console.error('Forgot password check failed:', error.code || 'UNKNOWN');
    return res.status(500).json({ error: 'Could not process password reset request.' });
  }
});

// Reset Password: Verify 6-digit emailed OTP code & store new Argon2id hash
app.post('/api/auth/reset-password', async (req, res) => {
  const { email, identifier, code, newPassword } = req.body || {};
  const rawInput =
    typeof identifier === 'string' && identifier.trim() ? identifier : email;
  if (typeof rawInput !== 'string' || typeof code !== 'string') {
    return res.status(400).json({ error: 'Email or username, 6-digit reset code, and new password are required.' });
  }

  const normalizedInput = rawInput.trim().toLowerCase();
  const looksLikeUsername = /^[a-z0-9_]{3,30}$/.test(normalizedInput);
  const looksLikeEmail =
    normalizedInput.length <= 254 &&
    /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedInput);

  if (!normalizedInput || (!looksLikeEmail && !looksLikeUsername)) {
    return res.status(400).json({ error: 'Enter a valid email address or username.' });
  }

  const pwError = validateStrongPasswordOnly(newPassword);
  if (pwError) {
    return res.status(400).json({ error: pwError });
  }

  try {
    await ensureDbInitialized();
    const found = await findRegisteredEmailAccount(normalizedInput);
    if (!found.exists) {
      return res.status(404).json({
        error: 'The email is not registered with us.',
      });
    }

    const targetEmail = (
      found.authUser?.email ||
      found.adminRecord?.email ||
      normalizedInput
    )
      .trim()
      .toLowerCase();

    const codeCheck = await verifyStoredCode(targetEmail, 'password_reset', code, {
      consume: true,
    });
    if (!codeCheck.ok) {
      return res.status(codeCheck.status).json({ error: codeCheck.error });
    }

    const passwordHash = await argon2.hash(newPassword, ARGON2_OPTIONS);
    let targetUserId;

    if (found.authUser) {
      targetUserId = found.authUser.id;
      await dbRun(
        `UPDATE auth_users
         SET password_hash = ?,
             failed_login_count = 0,
             failed_login_window_start = NULL,
             locked_until = NULL
         WHERE id = ?`,
        [passwordHash, targetUserId]
      );
      if (found.adminRecord || found.authUser.role === 'admin') {
        await dbRun(
          `UPDATE admin_accounts SET password_hash = ? WHERE id = ? OR LOWER(email) = ?`,
          [passwordHash, targetUserId, found.authUser.email.toLowerCase()]
        );
      }
      await dbRun(`DELETE FROM auth_sessions WHERE user_id = ?`, [targetUserId]);
    } else if (found.adminRecord) {
      targetUserId = found.adminRecord.id;
      await dbRun(
        `INSERT INTO auth_users (id, email, username, password_hash, role, status)
         VALUES (?, ?, ?, ?, 'admin', 'active')`,
        [
          targetUserId,
          found.adminRecord.email.toLowerCase(),
          found.adminRecord.username.toLowerCase(),
          passwordHash,
        ]
      );
      await dbRun(
        `UPDATE admin_accounts SET password_hash = ? WHERE id = ?`,
        [passwordHash, targetUserId]
      );
    } else {
      targetUserId = randomUUID();
      const safeUsername = buildSafeUsername(normalizedInput);
      const role = found.legacyRole === 'organizer' ? 'organizer' : 'visitor';
      await dbRun(
        `INSERT INTO auth_users (id, email, username, password_hash, role, status)
         VALUES (?, ?, ?, ?, ?, 'active')`,
        [targetUserId, normalizedInput, safeUsername, passwordHash, role]
      );
    }

    logSecurityEvent('password_reset_completed', targetUserId);
    return res.status(200).json({
      message: 'Password updated! You can now log in with your new password.',
    });
  } catch (error) {
    console.error('Reset password failed:', error.code || error.message || 'UNKNOWN');
    return res.status(500).json({ error: 'Could not reset password.' });
  }
});

// ============================================================================
// 6B. WEB ADMIN MAILBOX ROUTES (`/api/admin/mail/*` & `/api/mail/inbound`)
// Receive via support@festivalbuddy.live & send from support@ or noreply@
// ============================================================================
const ALLOWED_ADMIN_MAILBOXES = {
  'support@festivalbuddy.live': {
    from: 'Festival Buddy Support <support@festivalbuddy.live>',
    replyTo: 'support@festivalbuddy.live',
  },
  'noreply@festivalbuddy.live': {
    from: 'Festival Buddy <noreply@festivalbuddy.live>',
    replyTo: 'support@festivalbuddy.live',
  },
};

function escapeHtmlText(str) {
  return String(str || '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function secretsMatchConstantTime(provided, expected) {
  if (typeof provided !== 'string' || typeof expected !== 'string' || !expected) {
    return false;
  }
  const bufA = Buffer.from(provided, 'utf8');
  const bufB = Buffer.from(expected, 'utf8');
  if (bufA.length !== bufB.length) return false;
  return timingSafeEqual(bufA, bufB);
}

// List inbox / sent / all emails for Web Admin Panel
app.get('/api/admin/mail', requireRole('admin'), async (req, res) => {
  try {
    await ensureDbInitialized();
    const folder = String(req.query.folder || 'all').toLowerCase();
    const query = String(req.query.q || '').trim().toLowerCase();

    const conditions = [];
    const params = [];

    if (folder === 'inbox') {
      conditions.push(`direction = 'inbound'`);
    } else if (folder === 'sent') {
      conditions.push(`direction = 'outbound'`);
    }

    if (query) {
      const like = `%${query}%`;
      conditions.push(
        `(LOWER(from_address) LIKE ? OR LOWER(to_address) LIKE ? OR LOWER(subject) LIKE ? OR LOWER(text_body) LIKE ?)`
      );
      params.push(like, like, like, like);
    }

    const whereClause = conditions.length > 0 ? `WHERE ${conditions.join(' AND ')}` : '';
    const emails = await dbAll(
      `SELECT id, direction, mailbox, from_address, to_address, reply_to, subject,
              text_body, html_body, message_id, in_reply_to, sent_by_admin, is_read, created_at
       FROM admin_emails
       ${whereClause}
       ORDER BY created_at DESC, rowid DESC
       LIMIT 150`,
      params
    );

    const unreadRow = await dbGet(
      `SELECT COUNT(*) AS count FROM admin_emails WHERE direction = 'inbound' AND is_read = 0`
    );

    return res.status(200).json({
      emails,
      unreadCount: Number(unreadRow?.count || 0),
      inboundConfigured: Boolean(process.env.MAIL_WEBHOOK_SECRET),
    });
  } catch (error) {
    console.error('Fetch admin mail failed:', error.code || error.message || 'UNKNOWN');
    return res.status(500).json({ error: 'Could not load mailbox.' });
  }
});

// Send outbound email from support@festivalbuddy.live or noreply@festivalbuddy.live
app.post('/api/admin/mail/send', requireRole('admin'), async (req, res) => {
  const { fromMailbox, to, subject, body, inReplyTo } = req.body || {};

  const cleanMailbox = String(fromMailbox || 'support@festivalbuddy.live')
    .trim()
    .toLowerCase();
  const senderConfig = ALLOWED_ADMIN_MAILBOXES[cleanMailbox];
  if (!senderConfig) {
    return res.status(400).json({
      error: 'Sender must be support@festivalbuddy.live or noreply@festivalbuddy.live.',
    });
  }

  if (typeof to !== 'string' || !to.trim()) {
    return res.status(400).json({ error: 'Recipient email address is required.' });
  }

  const recipients = to
    .split(',')
    .map((item) => item.trim().toLowerCase())
    .filter(Boolean);

  if (recipients.length === 0 || recipients.length > 10) {
    return res.status(400).json({ error: 'Enter 1 to 10 valid recipient email addresses.' });
  }

  const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
  for (const addr of recipients) {
    if (addr.length > 254 || !emailRegex.test(addr)) {
      return res.status(400).json({ error: `Invalid recipient email address: ${addr}` });
    }
  }

  const cleanSubject = typeof subject === 'string' ? subject.trim() : '';
  const cleanBody = typeof body === 'string' ? body.trim() : '';
  if (!cleanSubject || cleanSubject.length > 200) {
    return res.status(400).json({ error: 'Subject is required (max 200 characters).' });
  }
  if (!cleanBody || cleanBody.length > 20000) {
    return res.status(400).json({ error: 'Email message body is required (max 20,000 characters).' });
  }

  try {
    await ensureDbInitialized();
    const htmlBody = `
      <div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Arial, sans-serif; max-width: 600px; margin: 0 auto; padding: 24px; color: #0f172a; line-height: 1.6;">
        <div style="border-bottom: 2px solid #7c3aed; padding-bottom: 12px; margin-bottom: 18px;">
          <strong style="font-size: 16px; color: #7c3aed;">Festival Buddy</strong>
        </div>
        <div style="white-space: pre-wrap; font-size: 14px;">${escapeHtmlText(cleanBody)}</div>
        <div style="margin-top: 28px; padding-top: 12px; border-top: 1px solid #e2e8f0; font-size: 12px; color: #64748b;">
          Sent via ${cleanMailbox} • festivalbuddy.live
        </div>
      </div>
    `.trim();

    const mailOptions = {
      from: senderConfig.from,
      replyTo: senderConfig.replyTo,
      to: recipients.join(', '),
      subject: cleanSubject,
      text: cleanBody,
      html: htmlBody,
    };
    if (typeof inReplyTo === 'string' && inReplyTo.trim()) {
      mailOptions.inReplyTo = inReplyTo.trim();
      mailOptions.references = inReplyTo.trim();
    }

    const info = await mailTransporter.sendMail(mailOptions);
    const id = randomUUID();
    const adminActor =
      req.authUser?.name || req.authUser?.username || 'Admin';
    const createdAt = new Date().toISOString();

    await dbRun(
      `INSERT INTO admin_emails
       (id, direction, mailbox, from_address, to_address, reply_to, subject,
        text_body, html_body, message_id, in_reply_to, sent_by_admin, is_read, created_at)
       VALUES (?, 'outbound', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, ?)`,
      [
        id,
        cleanMailbox,
        senderConfig.from,
        recipients.join(', '),
        senderConfig.replyTo,
        cleanSubject,
        cleanBody,
        htmlBody,
        info?.messageId || null,
        typeof inReplyTo === 'string' && inReplyTo.trim() ? inReplyTo.trim() : null,
        adminActor,
        createdAt,
      ]
    );

    const savedEmail = await dbGet(
      `SELECT id, direction, mailbox, from_address, to_address, reply_to, subject,
              text_body, html_body, message_id, in_reply_to, sent_by_admin, is_read, created_at
       FROM admin_emails WHERE id = ?`,
      [id]
    );

    logSecurityEvent('admin_email_sent', req.authUser?.id || null);
    return res.status(201).json({
      ok: true,
      message: `Email sent from ${cleanMailbox} to ${recipients.join(', ')}.`,
      email: savedEmail,
    });
  } catch (error) {
    console.error('Send admin email failed:', error.code || error.message || 'UNKNOWN');
    return res.status(502).json({
      error: 'Could not deliver email right now. Please check server mail logs.',
    });
  }
});

// Mark email read/unread
app.patch('/api/admin/mail/:id/read', requireRole('admin'), async (req, res) => {
  try {
    await ensureDbInitialized();
    const isRead = req.body?.isRead === false ? 0 : 1;
    await dbRun(`UPDATE admin_emails SET is_read = ? WHERE id = ?`, [
      isRead,
      req.params.id,
    ]);
    return res.status(200).json({ ok: true });
  } catch (error) {
    return res.status(500).json({ error: 'Could not update read state.' });
  }
});

// Delete email
app.delete('/api/admin/mail/:id', requireRole('admin'), async (req, res) => {
  try {
    await ensureDbInitialized();
    await dbRun(`DELETE FROM admin_emails WHERE id = ?`, [req.params.id]);
    return res.status(200).json({ ok: true });
  } catch (error) {
    return res.status(500).json({ error: 'Could not delete email.' });
  }
});

// Cloudflare Email Worker inbound webhook for support@festivalbuddy.live
app.post('/api/mail/inbound', async (req, res) => {
  const configuredSecret = process.env.MAIL_WEBHOOK_SECRET || '';
  if (!configuredSecret) {
    return res.status(503).json({
      error: 'Inbound mail webhook is not configured yet on server.',
    });
  }

  const providedSecret = req.headers['x-mail-webhook-secret'];
  if (!secretsMatchConstantTime(String(providedSecret || ''), configuredSecret)) {
    return res.status(401).json({ error: 'Invalid webhook secret.' });
  }

  try {
    await ensureDbInitialized();
    const body = req.body || {};
    let fromAddr = typeof body.from === 'string' ? body.from.trim() : '';
    let toAddr = typeof body.to === 'string' ? body.to.trim() : '';
    let replyToAddr = null;
    let subject = typeof body.subject === 'string' ? body.subject.trim() : '';
    let textBody = typeof body.text === 'string' ? body.text : '';
    let htmlBody = typeof body.html === 'string' ? body.html : null;
    let messageId = typeof body.messageId === 'string' ? body.messageId : null;
    let inReplyTo = typeof body.inReplyTo === 'string' ? body.inReplyTo : null;

    if (typeof body.raw === 'string' && body.raw.trim()) {
      const parsed = await simpleParser(body.raw);
      fromAddr = parsed.from?.text || fromAddr;
      toAddr = parsed.to?.text || toAddr;
      replyToAddr = parsed.replyTo?.text || null;
      subject = (parsed.subject || subject || '(No Subject)').trim();
      textBody =
        (parsed.text && parsed.text.trim()) ||
        (typeof parsed.html === 'string'
          ? parsed.html.replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim()
          : '');
      htmlBody = typeof parsed.html === 'string' ? parsed.html : null;
      messageId = parsed.messageId || messageId;
      inReplyTo =
        (typeof parsed.inReplyTo === 'string' ? parsed.inReplyTo : null) ||
        inReplyTo;
    }

    if (!fromAddr) fromAddr = 'unknown@sender';
    if (!toAddr) toAddr = 'support@festivalbuddy.live';
    if (!subject) subject = '(No Subject)';
    if (!textBody && htmlBody) {
      textBody = htmlBody.replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim();
    }

    const mailbox = toAddr.toLowerCase().includes('noreply@festivalbuddy.live')
      ? 'noreply@festivalbuddy.live'
      : 'support@festivalbuddy.live';

    const id = randomUUID();
    const createdAt = new Date().toISOString();
    await dbRun(
      `INSERT INTO admin_emails
       (id, direction, mailbox, from_address, to_address, reply_to, subject,
        text_body, html_body, message_id, in_reply_to, sent_by_admin, is_read, created_at)
       VALUES (?, 'inbound', ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, 0, ?)`,
      [
        id,
        mailbox,
        fromAddr.slice(0, 320),
        toAddr.slice(0, 320),
        replyToAddr ? replyToAddr.slice(0, 320) : null,
        subject.slice(0, 300),
        textBody.slice(0, 50000),
        htmlBody ? htmlBody.slice(0, 100000) : null,
        messageId,
        inReplyTo,
        createdAt,
      ]
    );

    logSecurityEvent('inbound_email_received');
    return res.status(201).json({ ok: true, id });
  } catch (error) {
    console.error('Inbound mail webhook failed:', error.code || error.message || 'UNKNOWN');
    return res.status(500).json({ error: 'Could not process inbound email.' });
  }
});

// ============================================================================
// 7a. AI BUDDY SPEECH BUBBLES (`/api/chat/bubbles`) -> Flask /bubbles
app.post('/api/chat/bubbles', async (req, res) => {
  const chatUrl =
    process.env.CHATBOT_URL ||
    process.env.CHATBOT_API_URL ||
    (!process.env.VERCEL ? 'http://127.0.0.1:5000/chat' : '');
  if (!chatUrl) return res.status(503).json({ error: 'Chatbot not configured' });
  const bubblesUrl = chatUrl.replace(/\/chat\/?$/, '/bubbles');
  try {
    const r = await fetch(bubblesUrl, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        role: typeof req.body.role === 'string' ? req.body.role : 'guest',
        userName: typeof req.body.userName === 'string' ? req.body.userName : null,
        count: Number(req.body.count) || 6,
        avoid: Array.isArray(req.body.avoid) ? req.body.avoid.slice(-30) : [],
      }),
      signal: AbortSignal.timeout(30000),
    });
    const data = await r.json().catch(() => ({}));
    if (r.ok && Array.isArray(data.messages) && data.messages.length) {
      return res.json({ messages: data.messages });
    }
    return res.status(502).json({ error: data.error || 'No bubble messages' });
  } catch (e) {
    return res.status(502).json({ error: e.message });
  }
});

// ============================================================================
// Passwordless read-only Demo Admin Portal, iPhone PWA Mobile App & Legal Web Pages
app.get('/demo', (req, res) => {
  return res.sendFile(path.join(__dirname, '..', 'public', 'index.html'));
});
app.get('/app', (req, res) => {
  return res.sendFile(path.join(__dirname, '..', 'public', 'index.html'));
});
app.get('/privacy', (req, res) => {
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  return res.send(PRIVACY_HTML);
});
app.get('/terms', (req, res) => {
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  return res.send(VISITOR_TERMS_HTML);
});
app.get('/organizer-terms', (req, res) => {
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  return res.send(ORGANIZER_TERMS_HTML);
});

// Direct Android APK download for presentation QR & Web Portal button
app.get('/download/festivalbuddy.apk', (req, res) => {
  const apkPath = path.join(__dirname, '..', 'downloads', 'festivalbuddy.apk');
  if (!fs.existsSync(apkPath)) {
    return res.status(404).json({ error: 'APK file not found on server.' });
  }
  res.setHeader('Content-Type', 'application/vnd.android.package-archive');
  res.setHeader('Content-Disposition', 'attachment; filename="festivalbuddy.apk"');
  return res.sendFile(apkPath);
});

// ============================================================================
// 7. AI CHATBOT ROUTE (`/api/chat`)
// Connects to Gemini 2.5 Flash / Chatbot Microservice
// ============================================================================
app.post('/api/chat', async (req, res) => {
  try {
    const { message } = req.body;
    if (!message || !message.trim()) {
      return res.status(400).json({ error: 'Message is required' });
    }

    // When configured, send chat to the current Flask chatbot service.
    // Set CHATBOT_URL to the Flask service's full /chat endpoint in production.
    const chatbotApiUrl =
      process.env.CHATBOT_URL ||
      process.env.CHATBOT_API_URL ||
      (!process.env.VERCEL ? 'http://127.0.0.1:5000/chat' : '');
    if (chatbotApiUrl) {
      try {
        const parsedLat =
          req.body.userLat !== null && req.body.userLat !== undefined && req.body.userLat !== ''
            ? Number(req.body.userLat)
            : NaN;
        const parsedLng =
          req.body.userLng !== null && req.body.userLng !== undefined && req.body.userLng !== ''
            ? Number(req.body.userLng)
            : NaN;
        const safeLat = Number.isFinite(parsedLat) && Math.abs(parsedLat) > 0.0001 ? parsedLat : null;
        const safeLng = Number.isFinite(parsedLng) && Math.abs(parsedLng) > 0.0001 ? parsedLng : null;

        // If the request carries a valid user session token, look up ONLY their own tickets
        let userTickets = null;
        try {
          const authUser = await resolveAuthenticatedUser(req);
          if (authUser && authUser.email) {
            const ticketRows = await dbAll(
              `SELECT COALESCE(p.name, pe.name, t.festivalName) AS festivalName,
                      COALESCE(p.dates, pe.dates, t.dates) AS dates,
                      COALESCE(p.city, pe.city, t.city) AS city,
                      t.ticketId,
                      t.purchasedAt
               FROM tickets t
               LEFT JOIN published_events p ON p.id = t.festivalId
               LEFT JOIN pending_event_approvals pe ON pe.id = t.festivalId
               WHERE LOWER(t.ownerEmail) = LOWER(?)
               ORDER BY t.purchasedAt DESC`,
              [authUser.email]
            );
            userTickets = Array.isArray(ticketRows) ? ticketRows : [];
          }
        } catch (_) {}

        const chatbotRes = await fetch(chatbotApiUrl, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            message,
            role: typeof req.body.role === 'string' ? req.body.role : 'guest',
            userName: typeof req.body.userName === 'string' ? req.body.userName : null,
            userLat: safeLat,
            userLng: safeLng,
            userTickets,
            conversation_history: Array.isArray(req.body.conversation_history)
              ? req.body.conversation_history.slice(-12)
              : [],
          }),
          signal: AbortSignal.timeout(75000),
        });
        const chatbotData = await chatbotRes.json().catch(() => ({}));
        if (chatbotRes.ok && typeof chatbotData.reply === 'string' && chatbotData.reply.trim()) {
          return res.json(chatbotData);
        }
      } catch (chatbotError) {
        console.warn('Flask chatbot unavailable:', chatbotError.message);
      }
    }

    // Keep Gemini credentials on the server and configure GEMINI_API_KEY there.
    const geminiKey = process.env.GEMINI_API_KEY;
    if (geminiKey) {
      const geminiModel = process.env.GEMINI_MODEL || 'gemini-3.5-flash-lite';
      const geminiUrl = `https://generativelanguage.googleapis.com/v1beta/models/${geminiModel}:generateContent?key=${geminiKey}`;
      const publishedRows = await dbAll(
        'SELECT * FROM published_events ORDER BY createdAt DESC'
      );
      const verifiedFestivals = publishedRows.map(row => formatEventRow(row, true));
      const systemContext = `You are Festival Buddy's official AI assistant.

LANGUAGE RULE:
- Always answer in the language of the user's current message, in every language.

STRICT INFORMATION RULES:
- The approved festival database below is the source of truth for festivals in Festival Buddy.
- For each festival question, verify that the exact requested fact is present in that festival's record.
- If the requested festival or fact is absent, reply only with a concise equivalent of "I don't have verified information about that." translated into the user's language.
- Do not add guesses, generic festival background, alternatives, or other unverified details.
- Never invent festival names, dates, locations, prices, lineups, venues or amenities.
- Keep the response short and friendly.

VERIFIED PUBLISHED FESTIVAL DATABASE:
${JSON.stringify(verifiedFestivals, null, 2)}

Current user question: ${message}`;
      const geminiRes = await fetch(geminiUrl, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          contents: [{ parts: [{ text: systemContext }] }]
        }),
        signal: AbortSignal.timeout(12000)
      });
      if (geminiRes.ok) {
        const gData = await geminiRes.json();
        const replyText = gData?.candidates?.[0]?.content?.parts?.[0]?.text;
        if (replyText) {
          return res.json({ reply: replyText, model: geminiModel });
        }
      }
    }

    // Conservative local fallback when Gemini and the Flask chatbot are unavailable.
    const lower = message.toLowerCase();
    const locale = /[çğıöşü]/i.test(lower) ||
      /\b(merhaba|selam|nasıl|nasil|nedir|hangi|bu|festival|bilgi|bilgim|bilet|hava|yok)\b/i.test(lower)
      ? 'tr'
      : /\b(hallo|hoi|welke|informatie|is|festival|weer|kaart|ticket)\b/i.test(lower)
        ? 'nl'
        : /\b(hola|qué|cual|información|festival|tiempo|billete)\b/i.test(lower)
          ? 'es'
          : /\b(bonjour|salut|quel|quelle|information|festival|météo|billet)\b/i.test(lower)
            ? 'fr'
            : /\b(hallo|welche|information|festival|wetter|ticket)\b/i.test(lower)
              ? 'de'
              : 'en';

    const fallbackText = {
      tr: {
        greeting: 'Merhaba! Festival hakkında sana nasıl yardımcı olabilirim?',
        unknown: 'Bu festival veya istenen bilgi için doğrulanmış bilgim yok.',
        listPrefix: 'Festival Buddy’de doğrulanmış festivaller:',
      },
      nl: {
        greeting: 'Hallo! Hoe kan ik je helpen met festivals?',
        unknown: 'Ik heb hierover geen geverifieerde informatie.',
        listPrefix: 'Geverifieerde festivals in Festival Buddy:',
      },
      es: {
        greeting: '¡Hola! ¿Cómo puedo ayudarte con los festivales?',
        unknown: 'No tengo información verificada sobre eso.',
        listPrefix: 'Festivales verificados en Festival Buddy:',
      },
      fr: {
        greeting: 'Bonjour ! Comment puis-je vous aider avec les festivals ?',
        unknown: "Je n’ai pas d’informations vérifiées à ce sujet.",
        listPrefix: 'Festivals vérifiés dans Festival Buddy :',
      },
      de: {
        greeting: 'Hallo! Wie kann ich dir bei Festivals helfen?',
        unknown: 'Ich habe dazu keine verifizierten Informationen.',
        listPrefix: 'Verifizierte Festivals in Festival Buddy:',
      },
      en: {
        greeting: 'Hi! How can I help you with festivals?',
        unknown: "I don't have verified information about that.",
        listPrefix: 'Verified festivals in Festival Buddy:',
      },
    }[locale];

    const greeting = /\b(hi|hello|hey|merhaba|selam|hallo|hoi|hola|bonjour|salut)\b/i.test(lower);
    if (greeting) {
      return res.json({ reply: fallbackText.greeting, model: 'festival-buddy-assistant' });
    }

    const publishedRows = await dbAll(
      'SELECT * FROM published_events ORDER BY createdAt DESC'
    );
    const matchingFestival = publishedRows.find((row) => {
      const name = String(row.name || '').toLowerCase().trim();
      return name && lower.includes(name);
    });

    if (matchingFestival) {
      const asksPrice = /\b(price|cost|ticket|fee|ücret|bilet|preis|prijs|precio|prix)\b/i.test(lower);
      const asksDate = /\b(date|dates|when|time|tarih|ne zaman|datum|wann|fecha|quand)\b/i.test(lower);
      const asksCity = /\b(city|where|location|şehir|sehir|nerede|stad|locatie|ciudad|ville|stadt)\b/i.test(lower);
      const asksVenue = /\b(venue|address|mekan|adres|locatie|plaats|dirección|adresse)\b/i.test(lower);

      if (asksPrice) {
        if (matchingFestival.priceEur != null) {
          return res.json({
            reply: `${matchingFestival.name}: €${matchingFestival.priceEur}`,
            model: 'festival-buddy-assistant',
          });
        }
        return res.json({ reply: fallbackText.unknown, model: 'festival-buddy-assistant' });
      }
      if (asksDate) {
        if (matchingFestival.dates) {
          return res.json({
            reply: `${matchingFestival.name}: ${matchingFestival.dates}`,
            model: 'festival-buddy-assistant',
          });
        }
        return res.json({ reply: fallbackText.unknown, model: 'festival-buddy-assistant' });
      }
      if (asksCity) {
        if (matchingFestival.city) {
          return res.json({
            reply: `${matchingFestival.name}: ${matchingFestival.city}`,
            model: 'festival-buddy-assistant',
          });
        }
        return res.json({ reply: fallbackText.unknown, model: 'festival-buddy-assistant' });
      }
      if (asksVenue) {
        if (matchingFestival.venueAddress) {
          return res.json({
            reply: `${matchingFestival.name}: ${matchingFestival.venueAddress}`,
            model: 'festival-buddy-assistant',
          });
        }
        return res.json({ reply: fallbackText.unknown, model: 'festival-buddy-assistant' });
      }

      const details = [
        matchingFestival.name,
        matchingFestival.dates ? `Dates: ${matchingFestival.dates}` : null,
        matchingFestival.city ? `City: ${matchingFestival.city}` : null,
        matchingFestival.venueAddress ? `Venue: ${matchingFestival.venueAddress}` : null,
        matchingFestival.priceEur != null ? `Price: €${matchingFestival.priceEur}` : null,
      ].filter(Boolean);
      return res.json({
        reply: details.join(' — '),
        model: 'festival-buddy-assistant',
      });
    }

    const asksForList =
      /\b(list|all|which|available|upcoming|liste|tüm|tum|hangi|festivaller|festival listesi|lijst|welke|lista|tous|alle)\b/i.test(lower);
    if (asksForList && Array.isArray(publishedRows) && publishedRows.length) {
      const festivalList = publishedRows
        .slice(0, 10)
        .map((row) => [row.name, row.dates, row.city].filter(Boolean).join(' — '))
        .join('\n');
      return res.json({
        reply: `${fallbackText.listPrefix}\n${festivalList}`,
        model: 'festival-buddy-assistant',
      });
    }

    if (/\b(festival|festivaller|festivals|festivale|feest)\b/i.test(lower)) {
      return res.json({ reply: fallbackText.unknown, model: 'festival-buddy-assistant' });
    }

    res.json({ reply: fallbackText.unknown, model: 'festival-buddy-assistant' });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

module.exports = app;

if (require.main === module && !process.env.VERCEL) {
  app.listen(PORT, '0.0.0.0', () => {
    console.log(`====================================================`);
    console.log(`🚀 Festival Buddy 5-Database SQLite API Server running!`);
    console.log(`Local Access:   http://localhost:${PORT}`);
    console.log(`Mode:           ${process.env.TURSO_DATABASE_URL ? 'Turso Cloud SQLite' : 'Local SQLite File'}`);
    console.log(`====================================================`);
  });
}

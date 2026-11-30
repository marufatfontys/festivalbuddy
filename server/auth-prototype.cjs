const express = require('express');
const session = require('express-session');
const argon2 = require('argon2');
const { createClient } = require('@libsql/client');
const { randomUUID, randomBytes } = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { pathToFileURL } = require('node:url');

const databasePath = path.join(
  os.homedir(),
  'FestivalBuddySecurityTest',
  'auth-test.db'
);

if (!fs.existsSync(databasePath)) {
  console.error('Run setup-auth-test.cjs first.');
  process.exit(1);
}

const db = createClient({
  url: pathToFileURL(databasePath).href
});

const app = express();

app.disable('x-powered-by');
app.use(express.json({ limit: '4kb' }));

// Local HTTP prototype settings only.
const sessionCookieOptions = {
  httpOnly: true,
  sameSite: 'strict',
  secure: false,
  path: '/'
};

app.use(session({
  name: 'fb.sid',
  secret: randomBytes(32).toString('hex'),
  resave: false,
  saveUninitialized: false,
  cookie: {
    ...sessionCookieOptions,
    maxAge: 15 * 60 * 1000
  }
}));

app.use('/api/auth', (req, res, next) => {
  res.set('Cache-Control', 'no-store');
  next();
});

function logSecurityEvent(event, userId = null) {
  console.log(JSON.stringify({
    timestamp: new Date().toISOString(),
    event,
    userId
  }));
}
function requireRole(requiredRole) {
  return (req, res, next) => {
    if (!req.session.userId) {
      return res.status(401).json({
        error: 'You must be logged in.'
      });
    }

    db.execute({
      sql: `
        SELECT role, status
        FROM auth_users
        WHERE id = ?
      `,
      args: [req.session.userId]
    })
      .then((result) => {
        const user = result.rows[0];

        if (
          !user ||
          user.status !== 'active' ||
          user.role !== requiredRole
        ) {
          return res.status(403).json({
            error: 'You do not have permission to perform this action.'
          });
        }

        req.userRole = user.role;
        next();
      })
      .catch(() => {
        return res.status(500).json({
          error: 'Access could not be checked.'
        });
      });
  };
}
// Registration
app.post('/api/auth/register', async (req, res) => {
  const { email, username, password, role } = req.body || {};

  if (
    typeof email !== 'string' ||
    typeof username !== 'string' ||
    typeof password !== 'string'
  ) {
    return res.status(400).json({
      error: 'Email, username, and password are required.'
    });
  }

  if (role !== undefined) {
    return res.status(400).json({
      error: 'You cannot choose an account role during registration.'
    });
  }

  const normalizedEmail = email.trim().toLowerCase();
  const normalizedUsername = username.trim().toLowerCase();

  if (
    normalizedEmail.length > 254 ||
    !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail)
  ) {
    return res.status(400).json({
      error: 'Enter a valid email address.'
    });
  }

  if (!/^[a-z0-9_]{3,30}$/.test(normalizedUsername)) {
    return res.status(400).json({
      error: 'Username must contain 3–30 letters, numbers, or underscores.'
    });
  }

  if (
    password.length < 9 ||
    password.length > 128 ||
    !/[A-Z]/.test(password) ||
    !/[a-z]/.test(password) ||
    !/[^A-Za-z0-9\s]/.test(password)
  ) {
    return res.status(400).json({
      error:
        'Password must contain 9–128 characters, an uppercase letter, ' +
        'a lowercase letter, and a special character.'
    });
  }

  try {
    const passwordHash = await argon2.hash(password, {
      type: argon2.argon2id,
      memoryCost: 19456,
      timeCost: 2,
      parallelism: 1
    });

    const userId = randomUUID();

    await db.execute({
      sql: `
        INSERT INTO auth_users
          (id, email, username, password_hash, role, status)
        VALUES (?, ?, ?, ?, 'visitor', 'active')
      `,
      args: [
        userId,
        normalizedEmail,
        normalizedUsername,
        passwordHash
      ]
    });

    return res.status(201).json({
      message: 'Account created.',
      user: {
        id: userId,
        email: normalizedEmail,
        username: normalizedUsername,
        role: 'visitor'
      }
    });
  } catch (error) {
    if (String(error.message).includes('UNIQUE constraint failed')) {
      return res.status(409).json({
        error: 'An account with that email or username already exists.'
      });
    }

    console.error('Registration failed:', error.code || 'UNKNOWN');

    return res.status(500).json({
      error: 'Account could not be created.'
    });
  }
});

// Login
// Login
app.post('/api/auth/login', async (req, res) => {
  const MAX_FAILURES = 5;
  const FAILURE_WINDOW_MS = 15 * 60 * 1000;
  const LOCKOUT_MS = 15 * 60 * 1000;
  const loginError = 'Incorrect email or password.';

  const { email, password } = req.body || {};

  if (
    typeof email !== 'string' ||
    typeof password !== 'string'
  ) {
    return res.status(400).json({
      error: 'Email and password are required.'
    });
  }

  const normalizedEmail = email.trim().toLowerCase();

  if (
    !normalizedEmail ||
    normalizedEmail.length > 254 ||
    !password ||
    password.length > 128
  ) {
    return res.status(400).json({
      error: 'Invalid login input.'
    });
  }

  let transaction;

  try {
    transaction = await db.transaction('write');

    const result = await transaction.execute({
      sql: `
        SELECT id, email, username, password_hash, role, status,
               failed_login_count, failed_login_window_start,
               locked_until
        FROM auth_users
        WHERE email = ?
      `,
      args: [normalizedEmail]
    });

    const user = result.rows[0];
    const now = Date.now();

    if (!user) {
      await transaction.commit();

      logSecurityEvent('credential_check_failed');

      return res.status(401).json({
        error: loginError
      });
    }

    const lockedUntil = Number(user.locked_until || 0);

    if (lockedUntil > now) {
      await transaction.commit();

      logSecurityEvent('login_blocked_locked_account', user.id);

      return res.status(401).json({
        error: loginError
      });
    }

    if (user.status !== 'active') {
      await transaction.commit();

      logSecurityEvent('credential_check_failed', user.id);

      return res.status(401).json({
        error: loginError
      });
    }

    const passwordMatches = await argon2.verify(
      user.password_hash,
      password
    );

    if (!passwordMatches) {
      const previousWindowStart = Number(
        user.failed_login_window_start || 0
      );

      const lockoutExpired =
        lockedUntil > 0 && lockedUntil <= now;

      const windowExpired =
        previousWindowStart === 0 ||
        now - previousWindowStart >= FAILURE_WINDOW_MS;

      const startNewWindow = lockoutExpired || windowExpired;

      const failureCount = startNewWindow
        ? 1
        : Number(user.failed_login_count || 0) + 1;

      const windowStart = startNewWindow
        ? now
        : previousWindowStart;

      const newLockedUntil = failureCount >= MAX_FAILURES
        ? now + LOCKOUT_MS
        : null;

      await transaction.execute({
        sql: `
          UPDATE auth_users
          SET failed_login_count = ?,
              failed_login_window_start = ?,
              locked_until = ?
          WHERE id = ?
        `,
        args: [
          failureCount,
          windowStart,
          newLockedUntil,
          user.id
        ]
      });

      await transaction.commit();

      logSecurityEvent('credential_check_failed', user.id);

      if (newLockedUntil !== null) {
        logSecurityEvent('account_temporarily_locked', user.id);
      }

      return res.status(401).json({
        error: loginError
      });
    }

    await transaction.execute({
      sql: `
        UPDATE auth_users
        SET failed_login_count = 0,
            failed_login_window_start = NULL,
            locked_until = NULL
        WHERE id = ?
      `,
      args: [user.id]
    });

    await transaction.commit();

    logSecurityEvent('credential_check_succeeded', user.id);

    await new Promise((resolve, reject) => {
      req.session.regenerate((error) => {
        if (error) return reject(error);
        resolve();
      });
    });

    req.session.userId = user.id;

    await new Promise((resolve, reject) => {
      req.session.save((error) => {
        if (error) return reject(error);
        resolve();
      });
    });

    logSecurityEvent('session_created', user.id);

    return res.status(200).json({
      message: 'Logged in.',
      user: {
        id: user.id,
        email: user.email,
        username: user.username,
        role: user.role
      }
    });
  } catch (error) {
    console.error('Login failed:', error.code || 'UNKNOWN');

    return res.status(500).json({
      error: 'Login could not be completed.'
    });
  } finally {
    if (transaction) {
      transaction.close();
    }
  }
});

// Check the current session
app.get('/api/auth/me', async (req, res) => {
  if (!req.session.userId) {
    return res.status(401).json({
      error: 'You are not logged in.'
    });
  }

  try {
    const result = await db.execute({
      sql: `
        SELECT id, email, username, role, status
        FROM auth_users
        WHERE id = ?
      `,
      args: [req.session.userId]
    });

    const user = result.rows[0];

    if (!user || user.status !== 'active') {
      return req.session.destroy((error) => {
        if (error) {
          return res.status(500).json({
            error: 'Session could not be ended.'
          });
        }

        res.clearCookie('fb.sid', sessionCookieOptions);

        return res.status(401).json({
          error: 'You are not logged in.'
        });
      });
    }

    return res.status(200).json({
      user: {
        id: user.id,
        email: user.email,
        username: user.username,
        role: user.role
      }
    });
  } catch (error) {
    console.error('Session check failed:', error.code || 'UNKNOWN');

    return res.status(500).json({
      error: 'Session could not be checked.'
    });
  }
});

// Logout
app.post('/api/auth/logout', (req, res) => {
  const userId = req.session.userId;

  req.session.destroy((error) => {
    if (error) {
      return res.status(500).json({
        error: 'Logout could not be completed.'
      });
    }

    res.clearCookie('fb.sid', sessionCookieOptions);

    if (userId) {
      logSecurityEvent('session_ended', userId);
    }

    return res.status(200).json({
      message: 'Logged out.'
    });
  });
});
// Organiser-only festival creation
app.post(
  '/api/organiser/festivals',
  requireRole('organiser'),
  (req, res) => {
    const { name, description } = req.body || {};

    if (
      typeof name !== 'string' ||
      typeof description !== 'string'
    ) {
      return res.status(400).json({
        error: 'Festival name and description are required.'
      });
    }

    const normalizedName = name.trim();
    const normalizedDescription = description.trim();

    if (
      !normalizedName ||
      normalizedName.length > 120 ||
      !normalizedDescription ||
      normalizedDescription.length > 1000
    ) {
      return res.status(400).json({
        error: 'Enter a festival name of up to 120 characters and a description of up to 1,000 characters.'
      });
    }

    logSecurityEvent(
      'festival_created',
      req.session.userId
    );

    return res.status(201).json({
      message: 'Festival record created.',
      festival: {
        name: normalizedName,
        description: normalizedDescription
      }
    });
  }
);
// Error handler
app.use((error, req, res, next) => {
  if (error.type === 'entity.too.large') {
    return res.status(413).json({
      error: 'Request is too large.'
    });
  }

  if (error.type === 'entity.parse.failed') {
    return res.status(400).json({
      error: 'Invalid JSON request.'
    });
  }

  console.error('Request failed:', error.code || 'UNKNOWN');

  return res.status(500).json({
    error: 'Unexpected server error.'
  });
});

// Server startup
const server = app.listen(3001, '127.0.0.1', () => {
  console.log('Local security prototype: http://127.0.0.1:3001');
  console.log('POST /api/auth/register');
  console.log('POST /api/auth/login');
  console.log('GET  /api/auth/me');
  console.log('POST /api/auth/logout');
  console.log('Press Ctrl+C to stop.');
});

server.on('error', (error) => {
  console.error('Server could not start:', error.message);
  db.close();
  process.exitCode = 1;
});
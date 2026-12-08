
const crypto = require('crypto');

const ALGORITHM = 'aes-256-gcm';
const VERSION = 'enc:v1:';

function getEncryptionKey() {
  const key = process.env.FESTIVALBUDDY_ENCRYPTION_KEY;

  if (!key) {
    throw new Error('FESTIVALBUDDY_ENCRYPTION_KEY is not configured');
  }

  const buffer = Buffer.from(key, 'base64');

  if (buffer.length !== 32) {
    throw new Error('Encryption key must be 32 bytes (base64 encoded)');
  }

  return buffer;
}

function isEncrypted(value) {
  return typeof value === 'string' && value.startsWith(VERSION);
}

function encrypt(value) {
  if (value == null) return value;
  if (isEncrypted(value)) return value;

  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv(
    ALGORITHM,
    getEncryptionKey(),
    iv
  );

  const encrypted = Buffer.concat([
    cipher.update(String(value), 'utf8'),
    cipher.final()
  ]);

  const authTag = cipher.getAuthTag();

  return VERSION + [
    iv.toString('base64'),
    authTag.toString('base64'),
    encrypted.toString('base64')
  ].join(':');
}

function decrypt(value) {
  if (value == null || !isEncrypted(value)) return value;

  const parts = value.slice(VERSION.length).split(':');

  if (parts.length !== 3) {
    throw new Error('Invalid encrypted data format');
  }

  const [iv, authTag, encrypted] = parts;

  const decipher = crypto.createDecipheriv(
    ALGORITHM,
    getEncryptionKey(),
    Buffer.from(iv, 'base64')
  );

  decipher.setAuthTag(Buffer.from(authTag, 'base64'));

  return Buffer.concat([
    decipher.update(Buffer.from(encrypted, 'base64')),
    decipher.final()
  ]).toString('utf8');
}

module.exports = {
  encrypt,
  decrypt,
  isEncrypted
};

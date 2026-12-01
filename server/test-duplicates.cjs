const assert = require('node:assert/strict');
const { createClient } = require('@libsql/client');
const { randomUUID } = require('node:crypto');
const os = require('node:os');
const path = require('node:path');
const { pathToFileURL } = require('node:url');

const databasePath = path.join(
  os.homedir(),
  'FestivalBuddySecurityTest',
  'auth-test.db'
);

const db = createClient({
  url: pathToFileURL(databasePath).href
});

async function testDuplicates() {
  try {
    const original = await db.execute({
      sql: 'SELECT * FROM auth_users WHERE email = ?',
      args: ['learning.visitor@example.com']
    });

    assert.equal(
      original.rows.length,
      1,
      'Run test-register.cjs successfully first.'
    );

    const account = original.rows[0];

    const cases = [
      {
        label: 'Duplicate email',
        email: account.email,
        username: `test_${randomUUID()}`,
        column: 'email'
      },
      {
        label: 'Duplicate email with different letter case',
        email: account.email.toUpperCase(),
        username: `test_${randomUUID()}`,
        column: 'email'
      },
      {
        label: 'Duplicate username',
        email: `${randomUUID()}@example.com`,
        username: account.username,
        column: 'username'
      },
      {
        label: 'Duplicate username with different letter case',
        email: `${randomUUID()}@example.com`,
        username: account.username.toUpperCase(),
        column: 'username'
      }
    ];

    await db.execute('BEGIN');

    try {
      for (const test of cases) {
        await assert.rejects(
          () => db.execute({
            sql: `
              INSERT INTO auth_users
                (id, email, username, password_hash)
              VALUES (?, ?, ?, ?)
            `,
            args: [
              randomUUID(),
              test.email,
              test.username,
              account.password_hash
            ]
          }),
          (error) =>
            error.message.includes('UNIQUE constraint failed') &&
            error.message.includes(`auth_users.${test.column}`),
          `${test.label} was not rejected as expected.`
        );

        console.log(`PASS: ${test.label} rejected.`);
      }

      const after = await db.execute({
        sql: 'SELECT * FROM auth_users WHERE id = ?',
        args: [account.id]
      });

      assert.deepEqual(after.rows, original.rows);
      console.log('PASS: Original account was not changed.');
    } finally {
      await db.execute('ROLLBACK');
    }

    console.log('\nAll duplicate-account tests passed.');
  } finally {
    db.close();
  }
}

testDuplicates().catch((error) => {
  console.error('TEST FAILED:', error.message);
  process.exitCode = 1;
});
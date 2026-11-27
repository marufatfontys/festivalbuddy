const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');

const endpoint = 'http://127.0.0.1:3001/api/auth/register';

async function register(details) {
  const response = await fetch(endpoint, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(details)
  });

  return {
    status: response.status,
    body: await response.json()
  };
}

async function runTests() {
  const suffix = randomUUID().replaceAll('-', '').slice(0, 16);

  const visitor = {
    email: `test.${suffix}@example.com`,
    username: `test_${suffix}`,
    password: 'Festival-Testing!927'
  };

  const success = await register(visitor);

  assert.equal(success.status, 201);
  assert.equal(success.body.user.role, 'visitor');
  assert.equal(success.body.user.email, visitor.email);

  assert.deepEqual(
    Object.keys(success.body.user).sort(),
    ['email', 'id', 'role', 'username']
  );

  console.log('PASS: Valid registration returns safe visitor details.');

  const cases = [
    {
      label: 'Duplicate email',
      changes: { username: `other_${suffix}` },
      expected: 409
    },
    {
      label: 'Duplicate username',
      changes: { email: `other.${suffix}@example.com` },
      expected: 409
    },
    {
      label: 'Password shorter than nine characters',
      changes: { password: 'Aa!23456' },
      expected: 400
    },
    {
      label: 'Password without uppercase letters',
      changes: { password: 'festival-testing!927' },
      expected: 400
    },
    {
      label: 'Password without lowercase letters',
      changes: { password: 'FESTIVAL-TESTING!927' },
      expected: 400
    },
    {
      label: 'Password without a special character',
      changes: { password: 'FestivalTesting927' },
      expected: 400
    },
    {
      label: 'Invalid email',
      changes: { email: 'not-an-email' },
      expected: 400
    },
    {
      label: 'Missing password',
      changes: { password: undefined },
      expected: 400
    },
    {
      label: 'Attempt to register as administrator',
      changes: { role: 'admin' },
      expected: 400
    }
  ];

  for (const test of cases) {
    const result = await register({
      ...visitor,
      ...test.changes
    });

    assert.equal(
      result.status,
      test.expected,
      `${test.label}: expected ${test.expected}, got ${result.status}`
    );

    assert.equal(typeof result.body.error, 'string');
    assert.equal(result.body.user, undefined);

    console.log(`PASS: ${test.label} rejected.`);
  }

  console.log('\nAll registration API tests passed.');
}

runTests().catch((error) => {
  console.error('TEST FAILED:', error.message);
  process.exitCode = 1;
});

const argon2 = require('argon2');
const assert = require('node:assert/strict');

async function testPasswordHashing() {
  const testPassword = 'Festival-Learning!927';

  const firstHash = await argon2.hash(testPassword, {
    type: argon2.argon2id
  });

  const secondHash = await argon2.hash(testPassword, {
    type: argon2.argon2id
  });

  assert.ok(firstHash.startsWith('$argon2id$'));
  console.log('PASS: A real Argon2id hash was generated.');

  assert.notEqual(firstHash, secondHash);
  console.log('PASS: Hashing the same password produced different hashes.');

  const correctPasswordWorks = await argon2.verify(
    firstHash,
    testPassword
  );

  assert.equal(correctPasswordWorks, true);
  console.log('PASS: The correct password was accepted.');

  const wrongPasswordWorks = await argon2.verify(
    firstHash,
    'Incorrect-Test-Password!123'
  );

  assert.equal(wrongPasswordWorks, false);
  console.log('PASS: An incorrect password was rejected.');

  console.log('\nAll password-hashing tests passed.');
}

testPasswordHashing().catch((error) => {
  console.error('TEST FAILED:', error.message);
  process.exitCode = 1;
});
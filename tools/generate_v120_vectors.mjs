// v120 uyumluluk vektörlerini, React uygulamasının kullandığı WebCrypto
// API'siyle üretir. Çıktı test/unit/crypto_test.dart içindeki sabitlerle
// karşılaştırılır. Bu dosya yalnızca doğrulama aracıdır, üretime girmez.

const b64 = (bytes) => Buffer.from(bytes).toString('base64');

// --- PIN: pinSecurity.js -------------------------------------------------
const pin = '1234';
const salt = Uint8Array.from({ length: 16 }, (_, i) => i);
const material = await crypto.subtle.importKey(
  'raw', new TextEncoder().encode(pin), 'PBKDF2', false, ['deriveBits'],
);
const bits = await crypto.subtle.deriveBits(
  { name: 'PBKDF2', hash: 'SHA-256', salt, iterations: 210000 },
  material, 256,
);
const pinValue = `pbkdf2:${b64(salt)}:${b64(new Uint8Array(bits))}`;

// --- AES-GCM: secureStorage.js -------------------------------------------
const keyBytes = Uint8Array.from({ length: 32 }, (_, i) => i);
const iv = Uint8Array.from({ length: 12 }, (_, i) => i);
const dateKey = '2026-11-18';
const plainText = '[{"id":"a","time":"12:34","text":"merhaba"}]';
const aesKey = await crypto.subtle.importKey(
  'raw', keyBytes, { name: 'AES-GCM' }, false, ['encrypt', 'decrypt'],
);
const encrypted = await crypto.subtle.encrypt(
  {
    name: 'AES-GCM',
    iv,
    additionalData: new TextEncoder().encode(dateKey),
  },
  aesKey,
  new TextEncoder().encode(plainText),
);
const combined = new Uint8Array(encrypted);

// --- XOR: cryptoUtils.js --------------------------------------------------
function xor(text, key) {
  const t = new TextEncoder().encode(text);
  const k = new TextEncoder().encode(key);
  return b64(Uint8Array.from(t, (byte, i) => byte ^ k[i % k.length]));
}

console.log('PIN_VALUE=' + pinValue);
console.log('AES_IV=' + b64(iv));
console.log('AES_DATA=' + b64(combined));
console.log('AES_PLAINTEXT=' + plainText);
console.log('AES_DATEKEY=' + dateKey);
console.log('XOR_VALUE=' + xor('günlük not', 'local_diary_user'));

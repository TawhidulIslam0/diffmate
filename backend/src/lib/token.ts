import jwt, { type SignOptions } from 'jsonwebtoken';

const rawSecret = process.env.JWT_SECRET;
if (!rawSecret || rawSecret.length < 32) {
  throw new Error('JWT_SECRET must be configured with 32+ characters');
}
const secret: string = rawSecret;

export function createToken(userId: string): string {
  const expiresIn = (process.env.JWT_EXPIRES_IN || '7d') as SignOptions['expiresIn'];
  return jwt.sign({ sub: userId }, secret, { expiresIn });
}

export function verifyToken(token: string): { sub: string } {
  return jwt.verify(token, secret) as { sub: string };
}
import jwt from 'jsonwebtoken';
const secret = process.env.JWT_SECRET;
if (!secret || secret.length < 32) throw new Error('JWT_SECRET must be configured with 32+ characters');
export function createToken(userId: string): string { return jwt.sign({ sub: userId }, secret, { expiresIn: process.env.JWT_EXPIRES_IN || '7d' }); }
export function verifyToken(token: string): { sub: string } { return jwt.verify(token, secret) as { sub: string }; }

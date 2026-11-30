import type { Request, Response, NextFunction } from 'express';
import { verifyToken } from '../lib/token';

declare global { namespace Express { interface Request { userId?: string } } }
export function requireAuth(req: Request, res: Response, next: NextFunction): void {
  const header = req.header('authorization');
  if (!header?.startsWith('Bearer ')) { res.status(401).json({ message: 'Authentication required' }); return; }
  try { req.userId = verifyToken(header.slice(7)).sub; next(); }
  catch { res.status(401).json({ message: 'Invalid or expired token' }); }
}

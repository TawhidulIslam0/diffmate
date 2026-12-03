import type { Request, Response, NextFunction } from 'express';
import { prisma } from '../lib/prisma';
import { verifyToken } from '../lib/token';

declare global { namespace Express { interface Request { userId?: string } } }
export function requireAuth(req: Request, res: Response, next: NextFunction): void {
  const header = req.header('authorization');
  if (!header?.startsWith('Bearer ')) { res.status(401).json({ message: 'Authentication required' }); return; }
  try { req.userId = verifyToken(header.slice(7)).sub; next(); }
  catch { res.status(401).json({ message: 'Invalid or expired token' }); }
}

export async function requirePro(req: Request, res: Response, next: NextFunction): Promise<void> {
  if (!req.userId) {
    res.status(401).json({ message: 'Authentication required' });
    return;
  }
  try {
    const user = await prisma.user.findUnique({
      where: { id: req.userId },
      select: { plan: true },
    });
    if (!user) {
      res.status(401).json({ message: 'Account not found' });
      return;
    }
    if (user.plan !== 'PRO') {
      res.status(403).json({ message: 'Cloud sync requires an active Pro plan' });
      return;
    }
    next();
  } catch (error) {
    next(error);
  }
}

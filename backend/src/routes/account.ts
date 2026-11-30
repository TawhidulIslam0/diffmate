import { Router } from 'express';
import { prisma } from '../lib/prisma';
import { requireAuth } from '../middleware/auth';
export const accountRouter = Router();
accountRouter.get('/', requireAuth, async (req, res) => {
  const user = await prisma.user.findUnique({ where: { id: req.userId }, select: { id: true, email: true, plan: true, createdAt: true } });
  if (!user) { res.status(404).json({ message: 'Account not found' }); return; }
  res.json({ user });
});

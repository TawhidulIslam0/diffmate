import { Router } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { hashPassword, verifyPassword } from '../lib/password';
import { createToken } from '../lib/token';

export const authRouter = Router();
const credentials = z.object({ email: z.string().email().max(254), password: z.string().min(8).max(128) });
authRouter.post('/register', async (req, res) => {
  const parsed = credentials.safeParse(req.body);
  if (!parsed.success) { res.status(400).json({ message: 'Valid email and password (8-128 characters) required' }); return; }
  const email = parsed.data.email.toLowerCase().trim();
  const existing = await prisma.user.findUnique({ where: { email } });
  if (existing) { res.status(409).json({ message: 'Email already registered' }); return; }
  const user = await prisma.user.create({ data: { email, passwordHash: await hashPassword(parsed.data.password) } });
  res.status(201).json({ token: createToken(user.id), user: { id: user.id, email: user.email, plan: user.plan } });
});
authRouter.post('/login', async (req, res) => {
  const parsed = credentials.safeParse(req.body);
  if (!parsed.success) { res.status(400).json({ message: 'Email and password required' }); return; }
  const user = await prisma.user.findUnique({ where: { email: parsed.data.email.toLowerCase().trim() } });
  if (!user || !(await verifyPassword(parsed.data.password, user.passwordHash))) { res.status(401).json({ message: 'Incorrect email or password' }); return; }
  res.json({ token: createToken(user.id), user: { id: user.id, email: user.email, plan: user.plan } });
});

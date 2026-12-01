import { Router } from 'express';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { requireAuth } from '../middleware/auth';

export const comparisonRouter = Router();

const payload = z.object({
  title: z.string().min(1).max(160),
  originalText: z.string().max(500_000),
  revisedText: z.string().max(500_000),
});

comparisonRouter.get('/', requireAuth, async (req, res) => {
  const records = await prisma.comparison.findMany({
    where: { userId: req.userId },
    orderBy: { createdAt: 'desc' },
    take: 100,
  });
  res.json({ comparisons: records });
});

comparisonRouter.post('/', requireAuth, async (req, res) => {
  const parsed = payload.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'Invalid comparison data' });
    return;
  }
  const record = await prisma.comparison.create({
    data: { ...parsed.data, userId: req.userId! },
  });
  res.status(201).json({ comparison: record });
});

comparisonRouter.delete('/:id', requireAuth, async (req, res) => {
  const id = Array.isArray(req.params.id) ? req.params.id[0] : req.params.id;
  if (!id) {
    res.status(400).json({ message: 'Invalid comparison id' });
    return;
  }

  const existing = await prisma.comparison.findFirst({
    where: { id, userId: req.userId },
  });
  if (!existing) {
    res.status(404).json({ message: 'Comparison not found' });
    return;
  }

  await prisma.comparison.delete({ where: { id: existing.id } });
  res.status(204).send();
});
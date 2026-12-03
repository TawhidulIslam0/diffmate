import { Router } from 'express';
import { randomUUID } from 'node:crypto';
import { z } from 'zod';
import { prisma } from '../lib/prisma';
import { requireAuth, requirePro } from '../middleware/auth';

export const comparisonRouter = Router();

const payload = z.object({
  clientId: z.string().min(1).max(64).optional(),
  title: z.string().min(1).max(160),
  originalText: z.string().max(500_000),
  revisedText: z.string().max(500_000),
  createdAt: z.string().datetime({ offset: true }).optional(),
});

comparisonRouter.get('/', requireAuth, requirePro, async (req, res) => {
  const rawCursor = req.query.cursor;
  const cursor = typeof rawCursor === 'string' ? rawCursor : undefined;
  if (cursor) {
    const cursorRecord = await prisma.comparison.findFirst({
      where: { id: cursor, userId: req.userId },
      select: { id: true },
    });
    if (!cursorRecord) {
      res.status(400).json({ message: 'Invalid comparison cursor' });
      return;
    }
  }
  const records = await prisma.comparison.findMany({
    where: { userId: req.userId },
    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    ...(cursor ? { cursor: { id: cursor }, skip: 1 } : {}),
    take: 101,
  });
  const hasMore = records.length > 100;
  const comparisons = hasMore ? records.slice(0, 100) : records;
  res.json({
    comparisons,
    nextCursor: hasMore ? comparisons[comparisons.length - 1].id : null,
  });
});

comparisonRouter.post('/', requireAuth, requirePro, async (req, res) => {
  const parsed = payload.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ message: 'Invalid comparison data' });
    return;
  }
  const { createdAt, ...comparison } = parsed.data;
  const userId = req.userId!;
  const clientId = comparison.clientId ?? randomUUID();
  const record = await prisma.comparison.upsert({
    where: { userId_clientId: { userId, clientId } },
    create: {
      ...comparison,
      clientId,
      createdAt: createdAt ? new Date(createdAt) : undefined,
      userId,
    },
    update: {},
  });
  res.status(201).json({ comparison: record });
});

comparisonRouter.delete('/client/:clientId', requireAuth, requirePro, async (req, res) => {
  const clientId = Array.isArray(req.params.clientId)
    ? req.params.clientId[0]
    : req.params.clientId;
  if (!clientId) {
    res.status(400).json({ message: 'Invalid comparison id' });
    return;
  }
  const record = await prisma.comparison.findUnique({
    where: { userId_clientId: { userId: req.userId!, clientId } },
    select: { id: true, deletedAt: true },
  });
  if (!record) {
    res.status(404).json({ message: 'Comparison not found' });
    return;
  }
  if (!record.deletedAt) {
    await prisma.comparison.update({
      where: { id: record.id },
      data: {
        deletedAt: new Date(),
        title: '',
        originalText: '',
        revisedText: '',
      },
    });
  }
  res.status(204).send();
});

comparisonRouter.delete('/:id', requireAuth, requirePro, async (req, res) => {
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

  await prisma.comparison.update({
    where: { id: existing.id },
    data: {
      deletedAt: new Date(),
      title: '',
      originalText: '',
      revisedText: '',
    },
  });
  res.status(204).send();
});
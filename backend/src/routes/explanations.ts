import { Router } from 'express';
import { rateLimit } from 'express-rate-limit';
import {
  AiExplanationError,
  explanationRequestSchema,
  generateAiExplanation,
} from '../lib/gemini_explanation';
import { requireAuth, requirePro } from '../middleware/auth';

export const explanationRouter = Router();

const explanationRateLimit = rateLimit({
  windowMs: 60 * 1000,
  limit: 10,
  standardHeaders: true,
  legacyHeaders: false,
});

explanationRouter.post(
  '/',
  requireAuth,
  requirePro,
  explanationRateLimit,
  async (req, res, next) => {
    const parsed = explanationRequestSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({
        message: 'A valid set of up to 20 changed text snippets is required.',
      });
      return;
    }

    try {
      res.json(await generateAiExplanation(parsed.data));
    } catch (error) {
      if (error instanceof AiExplanationError) {
        res.status(error.statusCode).json({ message: error.clientMessage });
        return;
      }
      next(error);
    }
  },
);

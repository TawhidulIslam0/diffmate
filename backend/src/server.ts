import 'dotenv/config';
import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import { rateLimit } from 'express-rate-limit';
import { authRouter } from './routes/auth';
import { accountRouter } from './routes/account';
import { comparisonRouter } from './routes/comparisons';
import { explanationRouter } from './routes/explanations';

const app = express();
app.use(helmet());
app.use(cors({ origin: process.env.CLIENT_ORIGIN === '*' ? true : process.env.CLIENT_ORIGIN }));
app.use(express.json({ limit: '8mb' }));
app.use(rateLimit({ windowMs: 15 * 60 * 1000, limit: 150, standardHeaders: true, legacyHeaders: false }));
app.get('/health', (_req, res) => res.json({ status: 'ok', service: 'DiffMate API' }));
app.use('/api/auth', authRouter);
app.use('/api/account', accountRouter);
app.use('/api/comparisons', comparisonRouter);
app.use('/api/explanations', explanationRouter);
app.use((err: unknown, _req: express.Request, res: express.Response, _next: express.NextFunction) => {
  console.error('Unhandled API error', err);
  res.status(500).json({ message: 'Internal server error' });
});

const port = Number(process.env.PORT || 4000);
app.listen(port, () => console.log(`DiffMate API listening on ${port}`));

import { describe, expect, it } from 'vitest';
import { z } from 'zod';
const credentials = z.object({ email: z.string().email(), password: z.string().min(8) });
describe('credentials validation', () => {
  it('accepts valid credentials', () => expect(credentials.safeParse({ email: 'user@example.com', password: 'password123' }).success).toBe(true));
  it('rejects short password', () => expect(credentials.safeParse({ email: 'user@example.com', password: 'short' }).success).toBe(false));
  it('rejects invalid email', () => expect(credentials.safeParse({ email: 'bad', password: 'password123' }).success).toBe(false));
});

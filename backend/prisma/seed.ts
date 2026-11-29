import 'dotenv/config';

import { PrismaClient } from '@prisma/client';
import bcrypt from 'bcryptjs';

const prisma = new PrismaClient();

async function main(): Promise<void> {
  const rawCode = process.env.INITIAL_BOSS_REGISTRATION_CODE;
  if (!rawCode) {
    throw new Error('INITIAL_BOSS_REGISTRATION_CODE must be supplied out-of-band.');
  }

  const expiresAt = new Date(process.env.INITIAL_BOSS_REGISTRATION_CODE_EXPIRES_AT ?? '');
  if (Number.isNaN(expiresAt.valueOf()) || expiresAt <= new Date()) {
    throw new Error('INITIAL_BOSS_REGISTRATION_CODE_EXPIRES_AT must be a future ISO timestamp.');
  }

  const activeCode = await prisma.registrationCode.findFirst({
    where: { usedAt: null, expiresAt: { gt: new Date() } },
  });
  if (activeCode) {
    console.log('An active registration code already exists; no new code was created.');
    return;
  }

  const rounds = Number(process.env.BCRYPT_ROUNDS ?? 12);
  const codeHash = await bcrypt.hash(rawCode, rounds);
  await prisma.registrationCode.create({ data: { codeHash, expiresAt } });
  console.log('Registration code hash created. The raw code was not persisted or returned.');
}

main()
  .catch((error: unknown) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(async () => prisma.$disconnect());

import 'dotenv/config';

import { PrismaClient, UserRole } from '@prisma/client';
import bcrypt from 'bcryptjs';

const prisma = new PrismaClient();

function required(name: string): string {
  const value = process.env[name]?.trim();
  if (!value) throw new Error(`${name} must be supplied out-of-band.`);
  return value;
}

async function main(): Promise<void> {
  const username = required('SYSTEM_ADMIN_USERNAME').toLowerCase();
  const password = process.env.SYSTEM_ADMIN_PASSWORD;
  const fullName = required('SYSTEM_ADMIN_FULL_NAME');
  const phone = required('SYSTEM_ADMIN_PHONE');
  const rounds = Number(process.env.BCRYPT_ROUNDS ?? 12);

  if (!password) throw new Error('SYSTEM_ADMIN_PASSWORD must be supplied out-of-band.');
  if (password.length < 8) throw new Error('SYSTEM_ADMIN_PASSWORD must contain at least 8 characters.');
  if (!Number.isInteger(rounds) || rounds < 10 || rounds > 31) throw new Error('BCRYPT_ROUNDS must be an integer between 10 and 31.');

  try {
    const existing = await prisma.user.findUnique({ where: { username } });
    if (existing) throw new Error('That username is already in use; no system administrator was created.');

    await prisma.user.create({
      data: {
        fullName,
        phone,
        username,
        passwordHash: await bcrypt.hash(password, rounds),
        role: UserRole.SYSTEM_ADMIN,
      },
    });
  } finally {
    await prisma.$disconnect();
  }

  console.log('System administrator created. The supplied password was not logged or persisted in plaintext.');
}

main().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : error);
  process.exitCode = 1;
});

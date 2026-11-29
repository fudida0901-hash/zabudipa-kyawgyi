import 'dotenv/config';

import { randomBytes } from 'node:crypto';

import { Prisma, PrismaClient } from '@prisma/client';
import bcrypt from 'bcryptjs';

const DEFAULT_EXPIRY = '15m';
const MAX_EXPIRY_MS = 90 * 24 * 60 * 60 * 1000;
const LOCK_KEY = 7_421_905;

type BootstrapOptions = {
  expiresAt: Date;
};

function printHelp(): void {
  console.log(`Usage: npm run bootstrap:registration-code -- [--expires-in=<duration>]

Generates one backend-only initial Boss registration code and prints it once.
The raw code is never stored, logged by the API, returned by an endpoint, or bundled into Flutter.

Examples:
  npm run bootstrap:registration-code -- --expires-in=15m
  npm run bootstrap:registration-code -- --expires-in=7d

Supported duration units: m (minutes), h (hours), d (days). Maximum: 90 days.`);
}

function parseOptions(args: string[]): BootstrapOptions {
  if (args.includes('--help') || args.includes('-h')) {
    printHelp();
    process.exit(0);
  }

  const unsupported = args.filter((arg) => !arg.startsWith('--expires-in='));
  if (unsupported.length > 0) {
    throw new Error(`Unsupported argument: ${unsupported[0]}. Use --help for usage.`);
  }

  const expiresIn = args.find((arg) => arg.startsWith('--expires-in='))?.split('=', 2)[1] ?? DEFAULT_EXPIRY;
  const match = /^(\d+)([mhd])$/.exec(expiresIn);
  if (!match) {
    throw new Error('Invalid --expires-in. Use a positive duration such as 30m, 24h, or 7d.');
  }

  const amount = Number(match[1]);
  const unit = match[2];
  const multiplier = unit === 'm' ? 60_000 : unit === 'h' ? 3_600_000 : 86_400_000;
  const durationMs = amount * multiplier;
  if (!Number.isSafeInteger(durationMs) || durationMs <= 0 || durationMs > MAX_EXPIRY_MS) {
    throw new Error('Registration code expiry must be greater than zero and no more than 90 days.');
  }

  return { expiresAt: new Date(Date.now() + durationMs) };
}

async function main(): Promise<void> {
  const { expiresAt } = parseOptions(process.argv.slice(2));
  const prisma = new PrismaClient();
  const rawCode = `TSM-${randomBytes(24).toString('base64url')}`;
  const rounds = Number(process.env.BCRYPT_ROUNDS ?? 12);

  if (!Number.isInteger(rounds) || rounds < 10 || rounds > 31) {
    throw new Error('BCRYPT_ROUNDS must be an integer between 10 and 31.');
  }

  try {
    await prisma.$transaction(
      async (tx) => {
        // Serialize bootstrap attempts so two operators cannot both create an initial code.
        await tx.$executeRaw`SELECT pg_advisory_xact_lock(${LOCK_KEY})`;

        const existingBoss = await tx.user.findFirst({ where: { role: 'BOSS' } });
        if (existingBoss) {
          throw new Error('The initial Boss account already exists; no registration code was created.');
        }

        const activeCode = await tx.registrationCode.findFirst({
          where: { usedAt: null, expiresAt: { gt: new Date() } },
        });
        if (activeCode) {
          throw new Error('An active registration code already exists; use it or wait for it to expire.');
        }

        const codeHash = await bcrypt.hash(rawCode, rounds);
        await tx.registrationCode.create({ data: { codeHash, expiresAt } });
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.Serializable },
    );
  } finally {
    await prisma.$disconnect();
  }

  console.log('\nInitial Boss registration code (showing once):');
  console.log(rawCode);
  console.log(`Expires at: ${expiresAt.toISOString()}`);
  console.log('Store this code in a password manager or secure operator channel. It cannot be recovered after this command exits.\n');
}

main().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : error);
  process.exitCode = 1;
});

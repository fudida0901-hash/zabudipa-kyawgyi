import { UserRole } from '@prisma/client';

export interface AuthenticatedUser {
  id: string;
  shopId: string | null;
  fullName: string;
  phone: string;
  username: string;
  role: UserRole;
  isActive: boolean;
}

export interface JwtPayload {
  sub: string;
}

export interface PublicUser {
  id: string;
  shopId: string | null;
  fullName: string;
  phone: string;
  username: string;
  role: UserRole;
  isActive: boolean;
  createdAt: Date;
}

export interface AuthResponse {
  accessToken: string;
  user: PublicUser;
}

export interface RegistrationCodeResponse {
  code: string;
  expiresAt: Date;
}

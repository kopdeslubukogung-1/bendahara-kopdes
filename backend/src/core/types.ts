import type { UserRole } from '../db/schema/enums.js';

export interface AuthContextUser {
  userId: string;
  sessionId: string;
  username: string;
  fullName: string;
  role: UserRole;
  mustChangePassword: boolean;
  hasPin: boolean;
}

export interface ClientMetadata {
  ipAddress: string;
  deviceName: string | null;
  platform: 'android' | 'web' | null;
  userAgent: string | null;
}

export interface AppVariables {
  auth: AuthContextUser;
  clientMeta: ClientMetadata;
}

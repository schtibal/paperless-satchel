CREATE TABLE "accounts" ("id" TEXT NOT NULL, "server_url" TEXT NOT NULL, "username" TEXT NOT NULL, "removing" INTEGER NOT NULL DEFAULT 0 CHECK ("removing" IN (0, 1)), PRIMARY KEY ("id"), UNIQUE ("server_url", "username"));
CREATE TABLE "settings" ("name" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("name"));

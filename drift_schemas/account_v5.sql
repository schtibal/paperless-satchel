CREATE TABLE "cached_files" ("kind" TEXT NOT NULL, "document_id" INTEGER NOT NULL, "modified" TEXT NOT NULL, "downloaded" TEXT NOT NULL, "file_name" TEXT NOT NULL, PRIMARY KEY ("kind", "document_id"));
CREATE TABLE "correspondents" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "document_count" INTEGER NOT NULL, "last_document" TEXT NULL, PRIMARY KEY ("id"));
CREATE TABLE "owners" ("account_id" TEXT NOT NULL, PRIMARY KEY ("account_id"));
CREATE TABLE "settings" ("name" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("name"));
CREATE TABLE "tags" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "color" INTEGER NULL, "document_count" INTEGER NULL, PRIMARY KEY ("id"));

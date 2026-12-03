CREATE TABLE "cached_files" ("kind" TEXT NOT NULL, "document_id" INTEGER NOT NULL, "modified" TEXT NOT NULL, "downloaded" TEXT NOT NULL, "file_name" TEXT NOT NULL, PRIMARY KEY ("kind", "document_id"));
CREATE TABLE "correspondents" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "document_count" INTEGER NOT NULL, "last_document" TEXT NULL, "retrieved" INTEGER NOT NULL, PRIMARY KEY ("id"));
CREATE TABLE "document_types" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "document_count" INTEGER NULL, "retrieved" INTEGER NOT NULL, PRIMARY KEY ("id"));
CREATE TABLE "documents" ("id" INTEGER NOT NULL, "title" TEXT NULL, "created" TEXT NULL, "added" INTEGER NULL, "modified" INTEGER NULL, "correspondent" INTEGER NULL, "document_type" INTEGER NULL, "tags" TEXT NULL, "storage_path" INTEGER NULL, "owner" INTEGER NULL, "shared" INTEGER NULL, "asn" INTEGER NULL, "page_count" INTEGER NULL, "notes" INTEGER NULL, "custom_fields" TEXT NULL, "retrieved" INTEGER NOT NULL, PRIMARY KEY ("id"));
CREATE TABLE "owners" ("account_id" TEXT NOT NULL, PRIMARY KEY ("account_id"));
CREATE TABLE "saved_views" ("id" INTEGER NOT NULL, "position" INTEGER NOT NULL, "definition" TEXT NOT NULL, "document_count" INTEGER NULL, "documents" TEXT NULL, "retrieved" INTEGER NOT NULL, PRIMARY KEY ("id"));
CREATE TABLE "settings" ("name" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("name"));
CREATE TABLE "tags" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, "color" INTEGER NULL, "document_count" INTEGER NULL, "retrieved" INTEGER NOT NULL, PRIMARY KEY ("id"));

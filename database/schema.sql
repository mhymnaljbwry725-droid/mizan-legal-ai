
-- =====================================================
-- MIZAN LEGAL AI
-- Iraqi Legal Intelligence Platform
-- Database Schema - Version 1.0
-- PostgreSQL
-- =====================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- =====================================================
-- 1. USERS
-- =====================================================

CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    full_name VARCHAR(200) NOT NULL,
    email VARCHAR(255) NOT NULL,
    password_hash TEXT NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'suspended', 'deleted')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_users_email
ON users (LOWER(email));

-- =====================================================
-- 2. ROLES AND PERMISSIONS
-- =====================================================

CREATE TABLE IF NOT EXISTS roles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    role_name VARCHAR(50) NOT NULL UNIQUE,
    description TEXT
);

CREATE TABLE IF NOT EXISTS user_roles (
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    role_id UUID NOT NULL REFERENCES roles(id) ON DELETE RESTRICT,
    assigned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (user_id, role_id)
);

INSERT INTO roles (role_name, description)
VALUES
('admin', 'System administrator'),
('legal_researcher', 'Legal researcher'),
('lawyer', 'Legal professional'),
('user', 'Regular platform user')
ON CONFLICT (role_name) DO NOTHING;

-- =====================================================
-- 3. LEGAL SOURCES
-- =====================================================

CREATE TABLE IF NOT EXISTS legal_sources (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    source_name VARCHAR(255) NOT NULL,
    source_type VARCHAR(100),
    official_url TEXT,
    institution VARCHAR(255),
    is_official BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- =====================================================
-- 4. IRAQI LEGISLATION
-- =====================================================

CREATE TABLE IF NOT EXISTS legislation (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title VARCHAR(500) NOT NULL,
    legislation_type VARCHAR(100) NOT NULL,
    legislation_number VARCHAR(50),
    legislation_year INTEGER,
    jurisdiction VARCHAR(100) NOT NULL DEFAULT 'Iraq',
    promulgation_date DATE,
    publication_number VARCHAR(100),
    publication_date DATE,
    status VARCHAR(30) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'amended', 'repealed', 'draft')),
    source_id UUID REFERENCES legal_sources(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_legislation_number_year
ON legislation (legislation_number, legislation_year);

CREATE INDEX IF NOT EXISTS idx_legislation_type
ON legislation (legislation_type);

CREATE INDEX IF NOT EXISTS idx_legislation_status
ON legislation (status);

-- =====================================================
-- 5. LEGISLATION VERSIONS
-- =====================================================

CREATE TABLE IF NOT EXISTS legislation_versions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    legislation_id UUID NOT NULL
        REFERENCES legislation(id) ON DELETE CASCADE,
    version_number INTEGER NOT NULL,
    full_text TEXT NOT NULL,
    effective_from DATE,
    effective_to DATE,
    source_url TEXT,
    is_verified BOOLEAN NOT NULL DEFAULT FALSE,
    verified_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (legislation_id, version_number)
);

-- =====================================================
-- 6. LEGAL ARTICLES
-- =====================================================

CREATE TABLE IF NOT EXISTS legal_articles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    legislation_id UUID NOT NULL
        REFERENCES legislation(id) ON DELETE CASCADE,
    article_number VARCHAR(50) NOT NULL,
    article_title VARCHAR(500),
    sort_order INTEGER,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (legislation_id, article_number)
);

-- =====================================================
-- 7. ARTICLE VERSIONS
-- =====================================================

CREATE TABLE IF NOT EXISTS article_versions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    article_id UUID NOT NULL
        REFERENCES legal_articles(id) ON DELETE CASCADE,
    version_number INTEGER NOT NULL,
    article_text TEXT NOT NULL,
    effective_from DATE,
    effective_to DATE,
    source_version_id UUID
        REFERENCES legislation_versions(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (article_id, version_number)
);

CREATE INDEX IF NOT EXISTS idx_article_versions_article
ON article_versions (article_id);

-- =====================================================
-- 8. LEGAL REFERENCES AND CITATIONS
-- =====================================================

CREATE TABLE IF NOT EXISTS legal_citations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    article_version_id UUID NOT NULL
        REFERENCES article_versions(id) ON DELETE CASCADE,
    cited_article_version_id UUID NOT NULL
        REFERENCES article_versions(id) ON DELETE RESTRICT,
    citation_type VARCHAR(50),
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (article_version_id <> cited_article_version_id)
);

-- =====================================================
-- 9. USER BOOKMARKS
-- =====================================================

CREATE TABLE IF NOT EXISTS user_bookmarks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL
        REFERENCES users(id) ON DELETE CASCADE,
    article_id UUID NOT NULL
        REFERENCES legal_articles(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (user_id, article_id)
);

-- =====================================================
-- 10. AI LEGAL QUESTIONS
-- =====================================================

CREATE TABLE IF NOT EXISTS ai_queries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID
        REFERENCES users(id) ON DELETE SET NULL,
    question TEXT NOT NULL,
    answer TEXT,
    model_name VARCHAR(100),
    answer_status VARCHAR(30) NOT NULL DEFAULT 'pending'
        CHECK (answer_status IN ('pending', 'completed', 'failed')),
    legal_disclaimer TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- =====================================================
-- 11. AI ANSWER SOURCES
-- =====================================================

CREATE TABLE IF NOT EXISTS ai_answer_sources (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    query_id UUID NOT NULL
        REFERENCES ai_queries(id) ON DELETE CASCADE,
    article_version_id UUID NOT NULL
        REFERENCES article_versions(id) ON DELETE RESTRICT,
    relevance_score NUMERIC(5,4),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (query_id, article_version_id)
);

-- =====================================================
-- 12. SECURITY AUDIT LOGS
-- =====================================================

CREATE TABLE IF NOT EXISTS audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    actor_user_id UUID
        REFERENCES users(id) ON DELETE SET NULL,
    action VARCHAR(100) NOT NULL,
    entity_type VARCHAR(100) NOT NULL,
    entity_id UUID,
    details JSONB NOT NULL DEFAULT '{}'::JSONB,
    ip_address INET,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_audit_logs_user
ON audit_logs (actor_user_id);

CREATE INDEX IF NOT EXISTS idx_audit_logs_created
ON audit_logs (created_at);

-- =====================================================
-- 13. DATA PROTECTION
-- =====================================================

CREATE TABLE IF NOT EXISTS user_consents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL
        REFERENCES users(id) ON DELETE CASCADE,
    consent_type VARCHAR(100) NOT NULL,
    consent_version VARCHAR(30) NOT NULL,
    accepted BOOLEAN NOT NULL,
    accepted_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- =====================================================
-- END OF MIZAN DATABASE SCHEMA
-- VERSION 1.0
-- =====================================================

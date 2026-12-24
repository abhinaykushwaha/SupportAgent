# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_24_000014) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pgcrypto"
  enable_extension "vector"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "agent_invites", force: :cascade do |t|
    t.bigint "app_id"
    t.bigint "invited_by_id", null: false
    t.string "email", null: false
    t.string "role", default: "agent", null: false
    t.string "token_digest", null: false
    t.datetime "expires_at", null: false
    t.datetime "accepted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["app_id"], name: "index_agent_invites_on_app_id"
    t.index ["email"], name: "index_agent_invites_on_email"
    t.index ["invited_by_id"], name: "index_agent_invites_on_invited_by_id"
    t.index ["token_digest"], name: "index_agent_invites_on_token_digest", unique: true
  end

  create_table "agent_sessions", force: :cascade do |t|
    t.bigint "agent_id", null: false
    t.string "token_digest", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.boolean "otp_verified", default: false, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["agent_id"], name: "index_agent_sessions_on_agent_id"
    t.index ["expires_at"], name: "index_agent_sessions_on_expires_at"
    t.index ["token_digest"], name: "index_agent_sessions_on_token_digest", unique: true
  end

  create_table "agents", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "name", null: false
    t.string "role", default: "agent", null: false
    t.string "otp_secret"
    t.boolean "otp_required_for_login", default: false, null: false
    t.boolean "active", default: true, null: false
    t.datetime "last_login_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_agents_on_email", unique: true
  end

  create_table "app_memberships", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.bigint "agent_id", null: false
    t.string "role", default: "agent", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["agent_id"], name: "index_app_memberships_on_agent_id"
    t.index ["app_id", "agent_id"], name: "index_app_memberships_on_app_id_and_agent_id", unique: true
    t.index ["app_id"], name: "index_app_memberships_on_app_id"
  end

  create_table "apps", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.jsonb "branding", default: {}, null: false
    t.jsonb "allowed_domains", default: [], null: false
    t.text "signing_public_key"
    t.text "ai_instructions"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "data_api_base_url"
    t.text "data_api_private_key_pem"
    t.text "data_api_public_key_pem"
    t.index ["slug"], name: "index_apps_on_slug", unique: true
  end

  create_table "articles", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.bigint "author_id"
    t.string "title", null: false
    t.string "slug", null: false
    t.string "locale", default: "en", null: false
    t.text "body", null: false
    t.string "status", default: "draft", null: false
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["app_id", "locale", "slug"], name: "index_articles_on_app_id_and_locale_and_slug", unique: true
    t.index ["app_id", "status", "locale"], name: "index_articles_on_app_id_and_status_and_locale"
    t.index ["app_id"], name: "index_articles_on_app_id"
    t.index ["author_id"], name: "index_articles_on_author_id"
  end

  create_table "audit_logs", force: :cascade do |t|
    t.bigint "app_id"
    t.string "actor_type", null: false
    t.bigint "actor_id"
    t.string "action", null: false
    t.string "target_type"
    t.bigint "target_id"
    t.jsonb "metadata", default: {}, null: false
    t.string "ip_address"
    t.datetime "created_at", null: false
    t.index ["action"], name: "index_audit_logs_on_action"
    t.index ["actor_type", "actor_id"], name: "index_audit_logs_on_actor_type_and_actor_id"
    t.index ["app_id", "created_at"], name: "index_audit_logs_on_app_id_and_created_at"
    t.index ["app_id"], name: "index_audit_logs_on_app_id"
  end

  create_table "chunks", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.bigint "article_id", null: false
    t.integer "chunk_index", null: false
    t.text "content", null: false
    t.vector "embedding", limit: 384
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["app_id", "article_id", "chunk_index"], name: "index_chunks_on_app_id_and_article_id_and_chunk_index", unique: true
    t.index ["app_id"], name: "index_chunks_on_app_id"
    t.index ["article_id"], name: "index_chunks_on_article_id"
  end

  create_table "contacts", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.string "external_user_id"
    t.string "name"
    t.string "email"
    t.boolean "verified", default: false, null: false
    t.string "locale", default: "en", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["app_id", "email"], name: "index_contacts_on_app_id_and_email"
    t.index ["app_id", "external_user_id"], name: "index_contacts_on_app_id_and_external_user_id", unique: true, where: "(external_user_id IS NOT NULL)"
    t.index ["app_id"], name: "index_contacts_on_app_id"
  end

  create_table "conversation_tags", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "tag_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["app_id", "conversation_id", "tag_id"], name: "index_conv_tags_on_app_conv_tag", unique: true
    t.index ["app_id"], name: "index_conversation_tags_on_app_id"
    t.index ["conversation_id"], name: "index_conversation_tags_on_conversation_id"
    t.index ["tag_id"], name: "index_conversation_tags_on_tag_id"
  end

  create_table "conversations", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "assigned_agent_id"
    t.string "status", default: "bot", null: false
    t.string "priority", default: "normal", null: false
    t.string "channel", default: "widget", null: false
    t.string "subject"
    t.boolean "bot_muted", default: false, null: false
    t.string "handoff_reason"
    t.datetime "last_message_at"
    t.datetime "resolved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "first_response_at"
    t.string "email_thread_token"
    t.index ["app_id", "assigned_agent_id"], name: "index_conversations_on_app_id_and_assigned_agent_id"
    t.index ["app_id", "contact_id"], name: "index_conversations_on_app_id_and_contact_id"
    t.index ["app_id", "first_response_at"], name: "index_conversations_on_app_id_and_first_response_at"
    t.index ["app_id", "last_message_at"], name: "index_conversations_on_app_id_and_last_message_at"
    t.index ["app_id", "status", "last_message_at"], name: "index_conversations_inbox_queue"
    t.index ["app_id", "status", "priority"], name: "index_conversations_on_app_id_and_status_and_priority"
    t.index ["app_id"], name: "index_conversations_on_app_id"
    t.index ["assigned_agent_id"], name: "index_conversations_on_assigned_agent_id"
    t.index ["contact_id"], name: "index_conversations_on_contact_id"
    t.index ["email_thread_token"], name: "index_conversations_on_email_thread_token", unique: true
  end

  create_table "data_tools", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.string "name", null: false
    t.string "description"
    t.jsonb "allowed_fields", default: [], null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["app_id", "name"], name: "index_data_tools_on_app_id_and_name", unique: true
    t.index ["app_id"], name: "index_data_tools_on_app_id"
  end

  create_table "messages", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.bigint "conversation_id", null: false
    t.string "sender_type", null: false
    t.bigint "sender_id"
    t.text "body", null: false
    t.string "client_message_id"
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["app_id", "conversation_id", "client_message_id"], name: "index_messages_on_app_conv_client_msg_id", unique: true, where: "(client_message_id IS NOT NULL)"
    t.index ["app_id", "conversation_id", "created_at"], name: "index_messages_on_app_id_and_conversation_id_and_created_at"
    t.index ["app_id"], name: "index_messages_on_app_id"
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
  end

  create_table "notes", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "agent_id", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["agent_id"], name: "index_notes_on_agent_id"
    t.index ["app_id", "conversation_id", "created_at"], name: "index_notes_on_app_id_and_conversation_id_and_created_at"
    t.index ["app_id"], name: "index_notes_on_app_id"
    t.index ["conversation_id"], name: "index_notes_on_conversation_id"
  end

  create_table "saved_replies", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.string "title", null: false
    t.string "shortcut", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["app_id", "shortcut"], name: "index_saved_replies_on_app_id_and_shortcut", unique: true
    t.index ["app_id"], name: "index_saved_replies_on_app_id"
  end

  create_table "tags", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.string "name", null: false
    t.string "color", default: "#64748b", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["app_id", "name"], name: "index_tags_on_app_id_and_name", unique: true
    t.index ["app_id"], name: "index_tags_on_app_id"
  end

  create_table "widget_sessions", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.bigint "contact_id", null: false
    t.string "token_digest", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["app_id"], name: "index_widget_sessions_on_app_id"
    t.index ["contact_id"], name: "index_widget_sessions_on_contact_id"
    t.index ["expires_at"], name: "index_widget_sessions_on_expires_at"
    t.index ["token_digest"], name: "index_widget_sessions_on_token_digest", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "agent_invites", "agents", column: "invited_by_id"
  add_foreign_key "agent_invites", "apps"
  add_foreign_key "agent_sessions", "agents"
  add_foreign_key "app_memberships", "agents"
  add_foreign_key "app_memberships", "apps"
  add_foreign_key "articles", "agents", column: "author_id"
  add_foreign_key "articles", "apps"
  add_foreign_key "audit_logs", "apps"
  add_foreign_key "chunks", "apps"
  add_foreign_key "chunks", "articles"
  add_foreign_key "contacts", "apps"
  add_foreign_key "conversation_tags", "apps"
  add_foreign_key "conversation_tags", "conversations"
  add_foreign_key "conversation_tags", "tags"
  add_foreign_key "conversations", "agents", column: "assigned_agent_id"
  add_foreign_key "conversations", "apps"
  add_foreign_key "conversations", "contacts"
  add_foreign_key "data_tools", "apps"
  add_foreign_key "messages", "apps"
  add_foreign_key "messages", "conversations"
  add_foreign_key "notes", "agents"
  add_foreign_key "notes", "apps"
  add_foreign_key "notes", "conversations"
  add_foreign_key "saved_replies", "apps"
  add_foreign_key "tags", "apps"
  add_foreign_key "widget_sessions", "apps"
  add_foreign_key "widget_sessions", "contacts"
end

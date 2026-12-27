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

ActiveRecord::Schema[8.1].define(version: 2026_12_27_000021) do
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

  create_table "agent_notifications", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.bigint "agent_id", null: false
    t.bigint "conversation_id", null: false
    t.string "kind", default: "conversation_alert", null: false
    t.string "title", null: false
    t.string "body"
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "public_uid", null: false
    t.index ["agent_id", "read_at", "created_at"], name: "index_agent_notifs_on_agent_read_created"
    t.index ["agent_id"], name: "index_agent_notifications_on_agent_id"
    t.index ["app_id", "agent_id", "conversation_id"], name: "index_agent_notifs_on_app_agent_conv"
    t.index ["app_id"], name: "index_agent_notifications_on_app_id"
    t.index ["conversation_id"], name: "index_agent_notifications_on_conversation_id"
    t.index ["public_uid"], name: "index_agent_notifications_on_public_uid", unique: true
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
    t.jsonb "feature_flags", default: {}, null: false
    t.bigint "app_id", null: false
    t.index ["app_id"], name: "index_agents_on_app_id"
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
    t.bigint "plan_id"
    t.string "approval_status", default: "approved", null: false
    t.datetime "terms_accepted_at"
    t.string "privacy_policy_version"
    t.datetime "approved_at"
    t.bigint "approved_by_admin_id"
    t.string "rejection_reason"
    t.string "owner_email"
    t.jsonb "feature_flags", default: {}, null: false
    t.string "public_uid", null: false
    t.index ["approval_status"], name: "index_apps_on_approval_status"
    t.index ["approved_by_admin_id"], name: "index_apps_on_approved_by_admin_id"
    t.index ["plan_id"], name: "index_apps_on_plan_id"
    t.index ["public_uid"], name: "index_apps_on_public_uid", unique: true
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
    t.string "public_uid", null: false
    t.index ["app_id", "locale", "slug"], name: "index_articles_on_app_id_and_locale_and_slug", unique: true
    t.index ["app_id", "status", "locale"], name: "index_articles_on_app_id_and_status_and_locale"
    t.index ["app_id"], name: "index_articles_on_app_id"
    t.index ["author_id"], name: "index_articles_on_author_id"
    t.index ["public_uid"], name: "index_articles_on_public_uid", unique: true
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
    t.string "public_uid", null: false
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
    t.index ["public_uid"], name: "index_conversations_on_public_uid", unique: true
  end

  create_table "data_tools", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.string "name", null: false
    t.string "description"
    t.jsonb "allowed_fields", default: [], null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "access_level", default: "user_verified", null: false
    t.string "protocol", default: "rest_v1", null: false
    t.jsonb "input_schema", default: {}, null: false
    t.string "endpoint_path"
    t.index ["app_id", "access_level", "active"], name: "index_data_tools_on_app_access_active"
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

  create_table "plans", force: :cascade do |t|
    t.string "slug", null: false
    t.string "name", null: false
    t.string "tagline"
    t.integer "price_monthly_inr", default: 0, null: false
    t.integer "max_agents", default: 2, null: false
    t.integer "max_monthly_conversations", default: 500, null: false
    t.boolean "ai_bot_enabled", default: false, null: false
    t.boolean "data_tools_enabled", default: false, null: false
    t.boolean "email_threading_enabled", default: false, null: false
    t.boolean "popular", default: false, null: false
    t.integer "position", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_plans_on_slug", unique: true
  end

  create_table "platform_admin_sessions", force: :cascade do |t|
    t.bigint "platform_admin_id", null: false
    t.string "token_digest", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.boolean "otp_verified", default: false, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_platform_admin_sessions_on_expires_at"
    t.index ["platform_admin_id"], name: "index_platform_admin_sessions_on_platform_admin_id"
    t.index ["token_digest"], name: "index_platform_admin_sessions_on_token_digest", unique: true
  end

  create_table "platform_admins", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "name", null: false
    t.string "otp_secret"
    t.boolean "otp_required_for_login", default: false, null: false
    t.boolean "active", default: true, null: false
    t.datetime "last_login_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_platform_admins_on_email", unique: true
  end

  create_table "promotional_campaigns", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.string "public_uid", null: false
    t.string "name", null: false
    t.string "occasion_type", default: "custom", null: false
    t.string "theme_preset", default: "clean_minimal", null: false
    t.jsonb "target_countries", default: ["ALL"], null: false
    t.string "headline", null: false
    t.text "subtext"
    t.string "discount_code"
    t.string "cta_label"
    t.string "cta_url"
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.boolean "active", default: true, null: false
    t.integer "priority", default: 0, null: false
    t.boolean "show_top_banner", default: true, null: false
    t.boolean "enable_marquee", default: true, null: false
    t.boolean "show_countdown", default: true, null: false
    t.boolean "enable_3d_atmosphere", default: true, null: false
    t.string "accent_color"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["app_id", "active", "priority"], name: "idx_promo_campaigns_app_active_priority"
    t.index ["app_id"], name: "index_promotional_campaigns_on_app_id"
    t.index ["public_uid"], name: "index_promotional_campaigns_on_public_uid", unique: true
    t.index ["starts_at", "ends_at"], name: "idx_promo_campaigns_schedule"
  end

  create_table "saved_replies", force: :cascade do |t|
    t.bigint "app_id", null: false
    t.string "title", null: false
    t.string "shortcut", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "public_uid", null: false
    t.index ["app_id", "shortcut"], name: "index_saved_replies_on_app_id_and_shortcut", unique: true
    t.index ["app_id"], name: "index_saved_replies_on_app_id"
    t.index ["public_uid"], name: "index_saved_replies_on_public_uid", unique: true
  end

  create_table "solid_cable_messages", force: :cascade do |t|
    t.binary "channel", null: false
    t.binary "payload", null: false
    t.datetime "created_at", null: false
    t.bigint "channel_hash", null: false
    t.index ["channel_hash"], name: "index_solid_cable_messages_on_channel_hash"
    t.index ["created_at"], name: "index_solid_cable_messages_on_created_at"
  end

  create_table "solid_cache_entries", force: :cascade do |t|
    t.binary "key", null: false
    t.binary "value", null: false
    t.datetime "created_at", null: false
    t.bigint "key_hash", null: false
    t.integer "byte_size", null: false
    t.index ["byte_size"], name: "index_solid_cache_entries_on_byte_size"
    t.index ["key_hash", "byte_size"], name: "index_solid_cache_entries_on_key_hash_and_byte_size"
    t.index ["key_hash"], name: "index_solid_cache_entries_on_key_hash", unique: true
  end

  create_table "solid_queue_batch_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "batch_id", null: false
    t.datetime "created_at", null: false
    t.index ["batch_id"], name: "index_solid_queue_batch_executions_on_batch_id"
    t.index ["job_id"], name: "index_solid_queue_batch_executions_on_job_id", unique: true
  end

  create_table "solid_queue_batches", force: :cascade do |t|
    t.string "active_job_batch_id"
    t.string "description"
    t.text "on_finish"
    t.text "on_success"
    t.text "on_failure"
    t.text "metadata"
    t.integer "total_jobs", default: 0, null: false
    t.integer "completed_jobs", default: 0, null: false
    t.integer "failed_jobs", default: 0, null: false
    t.datetime "enqueued_at"
    t.datetime "finished_at"
    t.datetime "failed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active_job_batch_id"], name: "index_solid_queue_batches_on_active_job_batch_id", unique: true
    t.index ["finished_at"], name: "index_solid_queue_batches_on_finished_at"
  end

  create_table "solid_queue_blocked_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.string "concurrency_key", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.index ["concurrency_key", "priority", "job_id"], name: "index_solid_queue_blocked_executions_for_release"
    t.index ["expires_at", "concurrency_key"], name: "index_solid_queue_blocked_executions_for_maintenance"
    t.index ["job_id"], name: "index_solid_queue_blocked_executions_on_job_id", unique: true
  end

  create_table "solid_queue_claimed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.bigint "process_id"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_claimed_executions_on_job_id", unique: true
    t.index ["process_id", "job_id"], name: "index_solid_queue_claimed_executions_on_process_id_and_job_id"
  end

  create_table "solid_queue_failed_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.text "error"
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_failed_executions_on_job_id", unique: true
  end

  create_table "solid_queue_jobs", force: :cascade do |t|
    t.string "queue_name", null: false
    t.string "class_name", null: false
    t.text "arguments"
    t.integer "priority", default: 0, null: false
    t.string "active_job_id"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.string "concurrency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "batch_id"
    t.index ["active_job_id"], name: "index_solid_queue_jobs_on_active_job_id"
    t.index ["batch_id"], name: "index_solid_queue_jobs_on_batch_id"
    t.index ["class_name"], name: "index_solid_queue_jobs_on_class_name"
    t.index ["finished_at"], name: "index_solid_queue_jobs_on_finished_at"
    t.index ["queue_name", "finished_at"], name: "index_solid_queue_jobs_for_filtering"
    t.index ["scheduled_at", "finished_at"], name: "index_solid_queue_jobs_for_alerting"
  end

  create_table "solid_queue_pauses", force: :cascade do |t|
    t.string "queue_name", null: false
    t.datetime "created_at", null: false
    t.index ["queue_name"], name: "index_solid_queue_pauses_on_queue_name", unique: true
  end

  create_table "solid_queue_processes", force: :cascade do |t|
    t.string "kind", null: false
    t.datetime "last_heartbeat_at", null: false
    t.bigint "supervisor_id"
    t.integer "pid", null: false
    t.string "hostname"
    t.text "metadata"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.index ["last_heartbeat_at"], name: "index_solid_queue_processes_on_last_heartbeat_at"
    t.index ["name", "supervisor_id"], name: "index_solid_queue_processes_on_name_and_supervisor_id", unique: true
    t.index ["supervisor_id"], name: "index_solid_queue_processes_on_supervisor_id"
  end

  create_table "solid_queue_ready_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_ready_executions_on_job_id", unique: true
    t.index ["priority", "job_id"], name: "index_solid_queue_poll_all"
    t.index ["queue_name", "priority", "job_id"], name: "index_solid_queue_poll_by_queue"
  end

  create_table "solid_queue_recurring_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "task_key", null: false
    t.datetime "run_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_recurring_executions_on_job_id", unique: true
    t.index ["task_key", "run_at"], name: "index_solid_queue_recurring_executions_on_task_key_and_run_at", unique: true
  end

  create_table "solid_queue_recurring_tasks", force: :cascade do |t|
    t.string "key", null: false
    t.string "schedule", null: false
    t.string "command", limit: 2048
    t.string "class_name"
    t.text "arguments"
    t.string "queue_name"
    t.integer "priority", default: 0
    t.boolean "static", default: true, null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_solid_queue_recurring_tasks_on_key", unique: true
    t.index ["static"], name: "index_solid_queue_recurring_tasks_on_static"
  end

  create_table "solid_queue_scheduled_executions", force: :cascade do |t|
    t.bigint "job_id", null: false
    t.string "queue_name", null: false
    t.integer "priority", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "created_at", null: false
    t.index ["job_id"], name: "index_solid_queue_scheduled_executions_on_job_id", unique: true
    t.index ["scheduled_at", "priority", "job_id"], name: "index_solid_queue_dispatch_all"
  end

  create_table "solid_queue_semaphores", force: :cascade do |t|
    t.string "key", null: false
    t.integer "value", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expires_at"], name: "index_solid_queue_semaphores_on_expires_at"
    t.index ["key", "value"], name: "index_solid_queue_semaphores_on_key_and_value"
    t.index ["key"], name: "index_solid_queue_semaphores_on_key", unique: true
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
  add_foreign_key "agent_notifications", "agents"
  add_foreign_key "agent_notifications", "apps"
  add_foreign_key "agent_notifications", "conversations"
  add_foreign_key "agent_sessions", "agents"
  add_foreign_key "agents", "apps"
  add_foreign_key "app_memberships", "agents"
  add_foreign_key "app_memberships", "apps"
  add_foreign_key "apps", "plans"
  add_foreign_key "apps", "platform_admins", column: "approved_by_admin_id"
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
  add_foreign_key "platform_admin_sessions", "platform_admins"
  add_foreign_key "promotional_campaigns", "apps"
  add_foreign_key "saved_replies", "apps"
  add_foreign_key "solid_queue_batch_executions", "solid_queue_batches", column: "batch_id", on_delete: :cascade
  add_foreign_key "solid_queue_batch_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_blocked_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_claimed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_failed_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_ready_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_recurring_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "solid_queue_scheduled_executions", "solid_queue_jobs", column: "job_id", on_delete: :cascade
  add_foreign_key "tags", "apps"
  add_foreign_key "widget_sessions", "apps"
  add_foreign_key "widget_sessions", "contacts"
end

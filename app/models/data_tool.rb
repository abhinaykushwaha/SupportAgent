class DataTool < ApplicationRecord
  ACCESS_LEVELS = %w[user_verified public_catalog].freeze
  PROTOCOLS = %w[rest_v1 mcp_http].freeze
  ALLOWED_SCHEMA_TYPES = %w[string integer number boolean array object].freeze
  ENDPOINT_PATH_FORMAT = /\A\/[a-zA-Z0-9\/_-]+\z/

  belongs_to :app

  validates :app_id, presence: true
  validates :name, presence: true, uniqueness: { scope: :app_id }, format: { with: /\A[a-z0-9_]+\z/ }
  validates :access_level, presence: true, inclusion: { in: ACCESS_LEVELS }
  validates :protocol, presence: true, inclusion: { in: PROTOCOLS }
  validates :endpoint_path, format: { with: ENDPOINT_PATH_FORMAT, message: "must be a safe relative path starting with /" }, allow_blank: true
  validate :allowed_fields_must_be_strings
  validate :input_schema_must_be_valid_object
  validate :endpoint_path_must_not_traverse

  scope :for_app, ->(app_id) { where(app_id: app_id) }
  scope :active, -> { where(active: true) }
  scope :public_catalog, -> { where(access_level: "public_catalog") }
  scope :user_verified, -> { where(access_level: "user_verified") }

  def public_catalog?
    access_level == "public_catalog"
  end

  def user_verified?
    access_level == "user_verified"
  end

  def mcp_http?
    protocol == "mcp_http"
  end

  def resolved_endpoint_path
    endpoint_path.presence || "/tools/#{name}"
  end

  def normalized_input_schema
    raw = input_schema.is_a?(Hash) ? input_schema : {}
    props = raw["properties"].is_a?(Hash) ? raw["properties"] : {}
    required = Array(raw["required"]).map(&:to_s).select { |k| props.key?(k) }

    {
      "type" => "object",
      "properties" => props,
      "required" => required,
      "additionalProperties" => false
    }
  end

  def openai_tool_definition
    {
      type: "function",
      function: {
        name: name,
        description: description.to_s.presence || "Read-only tool #{name}",
        parameters: normalized_input_schema
      }
    }
  end

  # Validates and strips unexpected params strictly against input_schema.
  # Never allows caller-supplied user_id override on user_verified tools.
  def sanitize_and_validate_arguments!(raw_args)
    args = raw_args.is_a?(Hash) ? raw_args.transform_keys(&:to_s) : {}
    schema = normalized_input_schema
    props = schema["properties"]
    required = schema["required"]

    return {} if props.empty?

    sanitized = {}
    props.each do |key, spec|
      next if key == "user_id" && user_verified?
      next unless args.key?(key)

      val = args[key]
      next if val.nil? && !required.include?(key)

      unless valid_value_for_spec?(val, spec.is_a?(Hash) ? spec : {})
        raise ArgumentError, "Invalid parameter '#{key}' for tool '#{name}'"
      end

      sanitized[key] = val
    end

    missing = required.reject { |key| sanitized.key?(key) && !sanitized[key].nil? && sanitized[key].to_s.strip.present? }
    raise ArgumentError, "Missing required parameter(s) for tool '#{name}': #{missing.join(', ')}" if missing.any?

    sanitized
  end

  private

  def allowed_fields_must_be_strings
    unless allowed_fields.is_a?(Array) && allowed_fields.all? { |f| f.is_a?(String) && f.present? }
      errors.add(:allowed_fields, "must be an array of non-empty strings")
    end
  end

  def input_schema_must_be_valid_object
    unless input_schema.is_a?(Hash)
      errors.add(:input_schema, "must be a JSON object")
      return
    end

    return if input_schema.empty?

    if input_schema.key?("properties") && !input_schema["properties"].is_a?(Hash)
      errors.add(:input_schema, "properties must be a JSON object")
      return
    end

    props = input_schema["properties"] || {}
    props.each do |key, spec|
      unless key.is_a?(String) && key.match?(/\A[a-zA-Z0-9_]+\z/)
        errors.add(:input_schema, "contains invalid property name '#{key}'")
      end
      if spec.is_a?(Hash) && spec["type"].present? && !ALLOWED_SCHEMA_TYPES.include?(spec["type"].to_s)
        errors.add(:input_schema, "property '#{key}' has unsupported type '#{spec['type']}'")
      end
    end
  end

  def endpoint_path_must_not_traverse
    return if endpoint_path.blank?

    if endpoint_path.include?("..") || endpoint_path.include?("//")
      errors.add(:endpoint_path, "cannot contain '..' or '//'")
    end
  end

  def valid_value_for_spec?(val, spec)
    expected_type = spec["type"]&.to_s
    ok = case expected_type
    when "string" then val.is_a?(String) && val.length <= 200
    when "integer" then val.is_a?(Integer)
    when "number" then val.is_a?(Numeric)
    when "boolean" then val == true || val == false
    when "array" then val.is_a?(Array) && val.length <= 20
    when "object" then val.is_a?(Hash)
    when nil, "" then true
    else false
    end

    return false unless ok
    return false if spec["enum"].is_a?(Array) && !spec["enum"].include?(val)

    true
  end
end

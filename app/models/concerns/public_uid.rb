module PublicUid
  extend ActiveSupport::Concern

  class_methods do
    def has_public_uid(prefix:)
      @public_uid_prefix = prefix.to_s

      before_validation :assign_public_uid, on: :create
      validates :public_uid, presence: true, uniqueness: true
    end

    def public_uid_prefix
      @public_uid_prefix || model_name.element.first(3)
    end

    def find_param!(param)
      value = param.to_s
      record = find_by(public_uid: value)
      return record if record
      return find(value) if value.match?(/\A\d+\z/)

      raise ActiveRecord::RecordNotFound, "Couldn't find #{name} with 'public_uid'=#{value}"
    end
  end

  def to_param
    public_uid.presence || super
  end

  private

  def assign_public_uid
    return if public_uid.present?

    loop do
      candidate = "#{self.class.public_uid_prefix}_#{SecureRandom.hex(6)}"
      unless self.class.exists?(public_uid: candidate)
        self.public_uid = candidate
        break
      end
    end
  end
end

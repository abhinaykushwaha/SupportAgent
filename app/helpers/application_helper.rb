module ApplicationHelper
  SAFE_MESSAGE_TOKEN_REGEX = /(\*\*[^*\n]+\*\*|https:\/\/[^\s<>"']+|\/help\/[a-zA-Z0-9\-_\/]+)/

  def format_safe_message(text, link_class: "underline decoration-cyan-400/50 underline-offset-2 font-medium text-cyan-300 hover:text-cyan-200")
    source = text.to_s
    return "" if source.empty?

    parts = []
    last_index = 0

    source.to_enum(:scan, SAFE_MESSAGE_TOKEN_REGEX).each do
      match = Regexp.last_match
      parts << source[last_index...match.begin(0)] if match.begin(0) > last_index

      token = match[1]
      if token.start_with?("**") && token.end_with?("**") && token.length > 4
        parts << content_tag(:strong, token[2...-2], class: "font-semibold text-white")
      else
        clean_href = token.sub(/[.,;:!?)]+\z/, "")
        trailing = token[clean_href.length..]

        if safe_message_href?(clean_href)
          label = clean_href.start_with?("/help/") ? "Open Help Article →" : clean_href
          parts << link_to(label, clean_href, target: "_blank", rel: "noopener noreferrer nofollow", class: link_class)
        else
          parts << clean_href
        end

        parts << trailing if trailing.present?
      end

      last_index = match.end(0)
    end

    parts << source[last_index..] if last_index < source.length
    safe_join(parts)
  end

  def contact_display_name(contact)
    contact.name.presence || contact.external_user_id.presence || contact.email.presence || "Anonymous User"
  end

  def contact_initials(contact)
    contact_display_name(contact).split(/\s+/).first(2).map { |part| part[0] }.join.upcase.presence || "U"
  end

  def conversation_channel_label(channel)
    case channel
    when "widget" then "Web Widget"
    when "email" then "Email"
    when "web_form" then "Public Form"
    else channel.to_s.humanize
    end
  end

  private

  def safe_message_href?(href)
    href.match?(%r{\A/help/[a-zA-Z0-9\-_/]+\z}) || href.match?(%r{\Ahttps://[^\s<>"']+\z})
  end
end

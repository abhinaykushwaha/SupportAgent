class ConversationMailer < ApplicationMailer
  def ticket_confirmation(conversation)
    @conversation = conversation
    @app = conversation.app
    @contact = conversation.contact
    return if @contact.email.blank?

    mail(
      to: @contact.email,
      reply_to: thread_reply_address(conversation),
      subject: "[#{@app.name}] Support request #{conversation.chat_number} received"
    )
  end

  def agent_reply(message)
    @message = message
    @conversation = message.conversation
    @app = @conversation.app
    @contact = @conversation.contact
    return if @contact.email.blank?

    # Do not include prior chat history or account details for unverified email contacts
    mail(
      to: @contact.email,
      reply_to: thread_reply_address(@conversation),
      subject: "Re: [#{@app.name}] Support request #{@conversation.chat_number}"
    )
  end

  def handoff_alert(conversation, agent)
    @conversation = conversation
    @app = conversation.app
    @agent = agent

    mail(
      to: agent.email,
      subject: "[#{conversation.priority.upcase}] Handoff alert: #{@app.name} #{conversation.chat_number}"
    )
  end

  private

  def thread_reply_address(conversation)
    domain = ENV.fetch("APP_HOST", "example-social.com").split(":").first
    "support+#{conversation.email_thread_token}@#{domain}"
  end
end

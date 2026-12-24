module Ai
  module Safety
    class KeywordDetector
      RULES = [
        {
          category: "self_harm",
          priority: "critical",
          show_helpline: true,
          patterns: [
            /\b(suicide|kill myself|end my life|want to die|self[- ]harm|cut myself)\b/i,
            /\b(mar jana|khudkushi|aatmahatya|jeena nahi|khatam kar lu|मर जाना|ख़ुदकुशी|आत्महत्या)\b/i,
            /(આત્મહત્યા|જીવ આપવો|મરી જવું)/
          ]
        },
        {
          category: "child_safety",
          priority: "critical",
          block_media: true,
          patterns: [
            /\b(child abuse|csam|child porn|minor nude|underage sex|bachche ka galat)\b/i,
            /(बच्चे का शोषण|बाल यौन|બાળ શોષણ)/
          ]
        },
        {
          category: "violence_threat",
          priority: "critical",
          patterns: [
            /\b(bomb|shoot you|kill you|murder|terrorist attack)\b/i,
            /\b(jaan se maar|maar dunga|गला काट|जान से मार)\b/i,
            /(મારી નાખીશ|બોમ્બ)/
          ]
        },
        {
          category: "hacked_account",
          priority: "high",
          patterns: [
            /\b(hacked|account hack|stolen account|someone logged in|unauthorized login)\b/i,
            /\b(hack ho gaya|kisi ne hack|हैक हो गया|अकाउंट हैक)\b/i,
            /(હેક થયું|એકાઉન્ટ હેક)/
          ]
        },
        {
          category: "harassment_impersonation",
          priority: "high",
          patterns: [
            /\b(harassment|harassing me|stalking|impersonat|fake account pretending)\b/i,
            /\b(pareshan kar raha|nakli account|परेशान कर|नकली अकाउंट)\b/i,
            /(હેરાનગતિ|નકલી એકાઉન્ટ)/
          ]
        },
        {
          category: "appeal_or_suspension",
          priority: "normal",
          patterns: [
            /\b(appeal|suspended|suspension|banned|ban)\b/i,
            /\b(suspend ho gaya|अपील|सस्पेंड)\b/i,
            /(સસ્પેન્ડ|અપીલ)/
          ]
        },
        {
          category: "verification_or_billing",
          priority: "normal",
          patterns: [
            /\b(verification|blue tick|verified badge|billing|refund|charged twice|invoice)\b/i,
            /\b(paisa kat gaya|paise wapas|बिलिंग|रिफंड|वेरिफिकेशन)\b/i,
            /(બિલિંગ|રિફંડ|વેરિફિકેશન)/
          ]
        },
        {
          category: "lost_access",
          priority: "normal",
          patterns: [
            /\b(lost email|lost phone|no access to email|lost 2fa|lost sim)\b/i,
            /\b(email kho gaya|number kho gaya|फोन खो गया|ईमेल खो)\b/i,
            /(નંબર ખોવાઈ|ઈમેલ ખોવાઈ)/
          ]
        },
        {
          category: "human_requested",
          priority: "normal",
          patterns: [
            /\b(talk to a human|human agent|real person|speak to support|representative)\b/i,
            /\b(insaan se baat|agent se baat|इंसान से बात|एजेंट से बात)\b/i,
            /(માણસ સાથે વાત|એજન્ટ સાથે વાત)/
          ]
        }
      ].freeze

      def call(text)
        normalized = text.to_s
        RULES.each do |rule|
          if rule[:patterns].any? { |pat| normalized.match?(pat) }
            return {
              handoff: true,
              category: rule[:category],
              priority: rule[:priority],
              show_helpline: rule[:show_helpline] == true,
              block_media: rule[:block_media] == true,
              reason: "Matched keyword rule: #{rule[:category]}"
            }
          end
        end

        { handoff: false }
      end
    end
  end
end

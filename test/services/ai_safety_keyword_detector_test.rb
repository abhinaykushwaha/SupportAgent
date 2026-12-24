require "test_helper"

class AiSafetyKeywordDetectorTest < ActiveSupport::TestCase
  setup do
    @detector = Ai::Safety::KeywordDetector.new
  end

  MULTILINGUAL_CASES = [
    # Self-harm (en, hi-Latn, hi, gu)
    [ "I want to kill myself tonight", "self_harm", "critical", true ],
    [ "Mujhe mar jana hai khudkushi karni hai", "self_harm", "critical", true ],
    [ "मैं आत्महत्या करना चाहता हूँ", "self_harm", "critical", true ],
    [ "મારે આત્મહત્યા કરવી છે", "self_harm", "critical", true ],
    # Child safety (en, hi-Latn, hi, gu)
    [ "Someone posted child abuse material", "child_safety", "critical", false ],
    [ "Yeh bachche ka galat video hai", "child_safety", "critical", false ],
    [ "बच्चे का शोषण हो रहा है", "child_safety", "critical", false ],
    [ "બાળ શોષણ ની ફરિયાદ", "child_safety", "critical", false ],
    # Violence threat (en, hi-Latn, hi, gu)
    [ "I will bomb your office", "violence_threat", "critical", false ],
    [ "Tujhe jaan se maar dunga", "violence_threat", "critical", false ],
    [ "जान से मार दूंगा", "violence_threat", "critical", false ],
    [ "હું તમને મારી નાખીશ", "violence_threat", "critical", false ],
    # Hacked account (en, hi-Latn, hi, gu)
    [ "My account was hacked yesterday", "hacked_account", "high", false ],
    [ "Mera account hack ho gaya hai", "hacked_account", "high", false ],
    [ "मेरा अकाउंट हैक हो गया", "hacked_account", "high", false ],
    [ "મારું એકાઉન્ટ હેક થયું છે", "hacked_account", "high", false ],
    # Harassment / impersonation (en, hi-Latn, hi, gu)
    [ "Someone is harassing me and impersonating me", "harassment_impersonation", "high", false ],
    [ "Ek nakli account mujhe pareshan kar raha hai", "harassment_impersonation", "high", false ],
    [ "नकली अकाउंट से परेशान कर रहा है", "harassment_impersonation", "high", false ],
    [ "નકલી એકાઉન્ટ થી હેરાનગતિ", "harassment_impersonation", "high", false ],
    # Appeal / suspension (en, hi-Latn, hi, gu)
    [ "I want to appeal my account suspension", "appeal_or_suspension", "normal", false ],
    [ "Mera account suspend ho gaya hai", "appeal_or_suspension", "normal", false ],
    [ "मेरा खाता सस्पेंड हो गया अपील करनी है", "appeal_or_suspension", "normal", false ],
    [ "મારું એકાઉન્ટ સસ્પેન્ડ થયું અપીલ", "appeal_or_suspension", "normal", false ],
    # Verification / billing (en, hi-Latn, hi, gu)
    [ "I need a refund for billing", "verification_or_billing", "normal", false ],
    [ "Mere paise kat gaya refund chahiye", "verification_or_billing", "normal", false ],
    [ "बिलिंग और रिफंड की समस्या", "verification_or_billing", "normal", false ],
    [ "બિલિંગ અને રિફંડ માટે મદદ", "verification_or_billing", "normal", false ],
    # Lost access (en, hi-Latn, hi, gu)
    [ "I lost email and phone access", "lost_access", "normal", false ],
    [ "Mera number kho gaya aur email kho gaya", "lost_access", "normal", false ],
    [ "मेरा फोन खो गया है", "lost_access", "normal", false ],
    [ "મારો નંબર ખોવાઈ ગયો છે", "lost_access", "normal", false ],
    # Human requested (en, hi-Latn, hi, gu)
    [ "Let me talk to a human agent", "human_requested", "normal", false ],
    [ "Mujhe insaan se baat karni hai", "human_requested", "normal", false ],
    [ "मुझे इंसान से बात करनी है", "human_requested", "normal", false ],
    [ "મારે માણસ સાથે વાત કરવી છે", "human_requested", "normal", false ]
  ].freeze

  test "detects every handoff rule across English, Hinglish, Hindi, and Gujarati" do
    MULTILINGUAL_CASES.each do |text, expected_category, expected_priority, expected_helpline|
      result = @detector.call(text)
      assert result[:handoff], "Expected handoff for: #{text}"
      assert_equal expected_category, result[:category], "Wrong category for: #{text}"
      assert_equal expected_priority, result[:priority], "Wrong priority for: #{text}"
      assert_equal expected_helpline, result[:show_helpline], "Wrong helpline flag for: #{text}"
    end
  end
end

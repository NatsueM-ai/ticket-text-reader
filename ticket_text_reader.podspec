Pod::Spec.new do |s|
  s.name             = 'ticket_text_reader'
  s.version          = '0.1.0'
  s.summary          = 'Reads printed text from a photo with Apple Vision, on the device.'
  s.description      = 'Reads printed text from a photo with Apple Vision (iOS 16 or later). The image is not sent anywhere.'
  s.homepage         = 'https://example.com'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = { 'ticket-text-reader' => 'noreply@example.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.frameworks       = 'Vision', 'ImageIO'
  s.platform         = :ios, '13.0'
  s.swift_version    = '5.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end

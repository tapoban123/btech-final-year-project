Pod::Spec.new do |s|
  s.name             = 'whisper_plugin'
  s.version          = '0.0.1'
  s.summary          = 'Native Whisper C++ on-device speech-to-text inference'
  s.homepage         = 'https://github.com/ggerganov/whisper.cpp'
  s.license          = { :type => 'MIT' }
  s.author           = { 'OmniDoc' => 'dev@omnidoc.ai' }
  s.source           = { :path => '.' }
  s.source_files     = 'src/**/*.{h,c,cpp}'
  s.public_header_files = 'src/**/*.h'
  s.platform         = :ios, '14.0'
  s.pod_target_xcconfig = {
    'CLANG_CXX_LANGUAGE_STANDARD' => 'c++17',
    'GCC_C_LANGUAGE_STANDARD' => 'c11',
    'OTHER_CFLAGS' => '-O3 -DGGML_USE_ACCELERATE',
    'OTHER_CPLUSPLUSFLAGS' => '-O3 -DGGML_USE_ACCELERATE',
  }
  s.frameworks       = 'Accelerate'
end

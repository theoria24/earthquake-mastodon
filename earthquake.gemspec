spec = Gem::Specification.new do |s|
  s.name = 'earthquake-mastodon'
  s.version = '0.1.0'
  s.authors = ['theoria24']
  s.email = ['theoria23@gmail.com']
  s.summary = 'Terminal-based Mastodon client with streaming support'
  s.description = 'Earthquake Mastodon is a terminal client for Mastodon with real-time streaming support'
  s.homepage = 'https://github.com/theoria24/earthquake-mastodon'
  s.license = 'MIT'

  s.files = Dir['bin/**/*', 'lib/**/*', 'README.md', 'LICENSE.txt', 'Rakefile']
  s.executables = ['earthquake-mastodon']
  s.require_paths = ['lib']
  s.required_ruby_version = '>= 2.6'

  s.add_dependency 'httparty', '~> 0.21'
  s.add_dependency 'io-console'
  s.add_dependency 'colorize', '~> 0.8'
  s.add_dependency 'tty-prompt'
  s.add_dependency 'tty-table'
  s.add_dependency 'eventmachine', '~> 1.2'
  s.add_dependency 'em-http-request', '~> 1.1'

  s.add_development_dependency 'rspec', '~> 3.12'
  s.add_development_dependency 'pry'
  s.add_development_dependency 'pry-byebug'
end

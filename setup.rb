#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"
require "json"
require "open3"
require "shellwords"
require "tempfile"

SETTING = /\A[ \t]*HOMEBREW_CASK_OPTS=/

def user_config
  base = ENV.values_at("XDG_CONFIG_HOME", "HOMEBREW_XDG_CONFIG_HOME").find { |v| !v.to_s.empty? }
  directory = base ? File.join(base, "homebrew") : File.join(Dir.home, ".homebrew")
  file = File.join(directory, "brew.env")
  File.symlink?(file) ? File.realpath(file) : file
end

def brew_options
  config, status = Open3.capture2("brew", "config")
  abort "Could not read Homebrew configuration." unless status.success?

  value = config[/^HOMEBREW_CASK_OPTS: (.*)$/, 1]
  return [] unless value

  value.start_with?("[") ? JSON.parse(value) : Shellwords.split(value)
rescue Errno::ENOENT
  abort "Install Homebrew and make sure brew is on your PATH."
rescue JSON::ParserError
  abort "Could not parse HOMEBREW_CASK_OPTS from brew config."
end

def updated_config(original, inherited, appdir)
  lines = original.lines
  settings = lines.grep(SETTING)
  # Homebrew reads the last active assignment and splits it with Shellwords.
  options = settings.empty? ? inherited : Shellwords.split(settings.last.sub(SETTING, "").strip)
  target = "--appdir=#{appdir}"
  if settings.one? && settings.last.end_with?("\n") && options.grep(/\A--appdir=/) == [target]
    return original
  end

  options = options.reject { |option| option.start_with?("--appdir=") }
  value = Shellwords.join(options + [target]).gsub('\\=', '=')
  position = lines.index { |line| line.match?(SETTING) } || lines.length
  lines.reject! { |line| line.match?(SETTING) }
  lines.last << "\n" if position == lines.length && !lines.empty? && !lines.last.end_with?("\n")
  lines.insert(position, "HOMEBREW_CASK_OPTS=#{value}\n").join
rescue ArgumentError
  abort "Check the quoting of HOMEBREW_CASK_OPTS in brew.env."
end

def replace_config(file, contents)
  Tempfile.create(".brew.env", File.dirname(file)) do |temp|
    temp.write(contents)
    temp.flush
    temp.chmod(File.stat(file).mode & 0o777) if File.exist?(file)
    File.rename(temp.path, file)
  end
end

abort "Run this as your own user, without sudo." if Process.uid.zero?

begin
  file = user_config
  appdir = File.join(Dir.home, "Applications")
  abort "The home directory must fit on one line." if appdir.match?(/[\r\n]/)
  inherited = brew_options
  FileUtils.mkdir_p(File.dirname(file), mode: 0o700)

  # Lock the directory so concurrent runs see the latest file after a rename.
  File.open(File.dirname(file)) do |directory|
    directory.flock(File::LOCK_EX)
    original = File.exist?(file) ? File.read(file) : ""
    updated = updated_config(original, inherited, appdir)
    FileUtils.mkdir_p(appdir)
    abort "Cannot write to #{appdir}." unless File.writable?(appdir)
    replace_config(file, updated) unless original == updated
  end

  unless brew_options.grep(/\A--appdir=/) == ["--appdir=#{appdir}"]
    abort "Homebrew did not pick up #{file}. Check for a system-wide override."
  end
  puts "Verified Homebrew cask app directory: #{appdir}"
  puts "Configuration: #{file}"
rescue SystemCallError => error
  abort error.message
end

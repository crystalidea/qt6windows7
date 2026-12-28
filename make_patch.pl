#!/usr/bin/env perl
#
# Makes one patch out of the backport, for the root of the Qt source tree (patch -p1).
# The files of this repository stay the source: change them and make the patch again.
#
# Usage:
#   perl make_patch.pl <unpatched Qt source tree> [output file]
#
#   perl make_patch.pl C:\qt-everywhere-src-6.8.6      -> qt6windows7.patch
#
# The tree has to be of the version README.md names: the files here are whole files of
# that version, so against another one the patch would also undo changes of Qt itself.

use strict;
use warnings;
use open IO => ':raw'; # line endings go through as they are, also from git

my ($source, $output) = @ARGV;

$output = 'qt6windows7.patch' unless defined $output;

die "Usage: perl $0 <unpatched Qt source tree> [output file]\n"
  unless defined $source && -f "$source/qtbase/.cmake.conf";

my ($version)        = slurp('README.md') =~ /supported version is \*\*([\d.]+)\*\*/;
my ($source_version) = slurp("$source/qtbase/.cmake.conf") =~ /QT_REPO_MODULE_VERSION "([\d.]+)"/;

die "README.md says Qt '$version', the source tree is Qt '$source_version'\n" if $version ne $source_version;

my @modules = grep { -d } glob('qt*');
my @files   = split /\n/, `git ls-files --cached --others --exclude-standard -- @modules`;

die "No files of the backport found, run the script from its folder\n" unless @files;

chomp(my $commit = `git log -1 --format=%h -- @modules`);
$commit .= ' with uncommitted changes' if `git status --porcelain -- @modules`;

my $patch = <<"END";
The qt6windows7 backport: keeps Qt $version running on Windows 7, 8 and 8.1

Made by make_patch.pl of https://github.com/crystalidea/qt6windows7 from
$commit. Don't edit it: change the files there and make it again. The README
there says what each change is for.

END

for my $file (@files) {
    my $old = -f "$source/$file" ? "$source/$file" : '/dev/null';

    my ($hunks) = `git diff --no-index --no-color --no-ext-diff -U3 "$old" "$file"` =~ /^(\@\@ .*)/ms;

    # Every file here is a patched one, so an equal one means that the tree is not pristine
    die "$file is the same in '$source': the source tree already has the backport\n" unless defined $hunks;

    $patch .= '--- ' . ($old eq '/dev/null' ? $old : "a/$file") . "\n+++ b/$file\n$hunks";
}

open(my $out, '>', $output) or die "Cannot write '$output': $!\n";
print $out $patch;
close($out) or die "Cannot write '$output': $!\n";

printf "%d files of Qt %s -> %s\n", scalar @files, $version, $output;

sub slurp
{
    my ($path) = @_;

    open(my $in, '<', $path) or die "Cannot read '$path': $!\n";
    local $/;
    return <$in>;
}

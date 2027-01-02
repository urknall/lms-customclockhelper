#    Part of the Custom Clock Helper plugin
# 
#    This program is free software; you can redistribute it and/or modify
#    it under the terms of the GNU General Public License as published by
#    the Free Software Foundation; either version 2 of the License, or
#    (at your option) any later version.
#
#    This program is distributed in the hope that it will be useful,
#    but WITHOUT ANY WARRANTY; without even the implied warranty of
#    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
#    GNU General Public License for more details.
#
#    You should have received a copy of the GNU General Public License
#    along with this program; if not, write to the Free Software
#    Foundation, Inc., 59 Temple Place, Suite 330, Boston, MA  02111-1307  USA
package Plugins::CustomClockHelper::Fonts;

# Lists the fonts behind the font URLs of the user's own styles, so they can
# be chosen and previewed on the style settings page.

use strict;

use Archive::Zip qw(:ERROR_CODES);
use File::Temp;
use LWP::UserAgent;
use Storable qw(dclone);

use Slim::Utils::Log;

my $log = logger('plugin.customclockhelper');

my $MAX_DOWNLOAD = 20 * 1024 * 1024;
my $MAX_FONT = 20 * 1024 * 1024;
my $MAX_FONTS = 200;

my %cache = ();             # url => { time => epoch, fonts => { file => { name, data } } }
my $cacheTTL = 3600;        # fonts found
my $retryTTL = 300;         # nothing found, before trying again

# The http font URLs of the user's own styles. Only these are ever fetched.
sub getUrls {
	my %urls = ();
	my $styles = Plugins::CustomClockHelper::Plugin::getStyles(1);
	for my $style (values %$styles) {
		for my $source ($style, @{$style->{'items'}}) {
			$urls{$source->{'fonturl'}} = 1 if _isHttp($source->{'fonturl'});
		}
	}
	return sort keys %urls;
}

sub _isHttp {
	my $url = shift;
	return defined($url) && !ref($url) && $url =~ m{^https?://}i;
}

# A copy of the style with one font URL for the whole style. Styles made before
# that setting existed have the URL in every item. Items keep only a URL that
# the one of the style can't replace.
sub normalizeStyle {
	my $style = shift;

	return $style if ref($style) ne 'HASH' || ref($style->{'items'}) ne 'ARRAY';
	$style = dclone($style);
	my @items = grep { ref($_) eq 'HASH' && defined($_->{'fontfile'}) && !ref($_->{'fontfile'}) && $_->{'fontfile'} ne '' } @{$style->{'items'}};
	my %own = map { $_ => 1 } getUrls();

	if(!defined($style->{'fonturl'})) {
		my %count = ();
		for my $item (@items) {
			my $url = $item->{'fonturl'};
			if(!defined($url) || $url eq '') {
				# Drawn in the default font until now, keep it that way
				$item->{'fontfile'} = '';
			}elsif(_isHttp($url) && $url !~ /\.ttf$/i) {
				$count{$url}++;
			}
		}
		# The one used most, but a URL that works goes first
		my %works = map { $_ => ($own{$_} && %{_load($_)} ? 1 : 0) } keys %count;
		my ($url) = sort { $works{$b} <=> $works{$a} || $count{$b} <=> $count{$a} || $a cmp $b } keys %count;
		$style->{'fonturl'} = defined($url) ? $url : '';
	}
	my $url = $style->{'fonturl'};
	if(_isHttp($url)) {
		# The applet stores fonts by file name, so the same file name is the
		# same font whatever URL it came from.
		my $fonts = $own{$url} ? _load($url) : {};
		for my $item (@items) {
			$item->{'fonturl'} = '' if _isHttp($item->{'fonturl'}) && ($item->{'fonturl'} eq $url || $fonts->{$item->{'fontfile'}});
		}
	}
	return $style;
}

# The items as the applet expects them, with the font URL in every item that
# uses a font of the style.
sub expandItems {
	my $style = shift;

	my ($url, $items) = @$style{qw(fonturl items)};
	return $items if !_isHttp($url) || ref($items) ne 'ARRAY';
	return [ map {
		ref($_) eq 'HASH' && defined($_->{'fontfile'}) && $_->{'fontfile'} ne '' && (!defined($_->{'fonturl'}) || $_->{'fonturl'} eq '')
			? { %$_, 'fonturl' => $url } : $_
	} @$items ];
}

# [ { url, file, name } ] sorted by name, of one URL or of all of them. The
# applet stores fonts by file name, so a file that several URLs offer is listed
# once.
sub getFonts {
	my $only = shift;

	my @fonts = ();
	my %seen = ();
	for my $url (grep { !$only || $_ eq $only } getUrls()) {
		my $found = _load($url);
		push @fonts, map { { 'url' => $url, 'file' => $_, 'name' => $found->{$_}->{'name'} } } grep { !$seen{$_}++ } sort keys %$found;
	}
	return [ sort { lc($a->{'name'}) cmp lc($b->{'name'}) || $a->{'url'} cmp $b->{'url'} } @fonts ];
}

# The contents of one font, or undef if it isn't a font of the user's styles.
sub getFontData {
	my ($url, $file) = @_;

	return undef if !defined($url) || !defined($file) || !grep { $_ eq $url } getUrls();
	my $font = _load($url)->{$file};
	return $font ? $font->{'data'} : undef;
}

sub _load {
	my $url = shift;

	my $cached = $cache{$url};
	if($cached && time() - $cached->{'time'} < (%{$cached->{'fonts'}} ? $cacheTTL : $retryTTL)) {
		return $cached->{'fonts'};
	}
	my $http = LWP::UserAgent->new;
	$http->timeout(5);
	$http->max_size($MAX_DOWNLOAD);
	my $response = $http->get($url);
	my $fonts = {};
	if($response->is_success && !$response->header('Client-Aborted')) {
		# The applet takes every URL that doesn't end in .ttf for a zip file
		if($url =~ m{([^/]+\.ttf)$}i) {
			_addFont($fonts, $1, $response->content);
		}else {
			$fonts = _unzip($response->content);
		}
	}else {
		$log->warn("Unable to get fonts from $url: ".$response->status_line);
	}
	$cache{$url} = { 'time' => time(), 'fonts' => $fonts };
	return $fonts;
}

sub _unzip {
	my $content = shift;

	my $fonts = {};
	if($content !~ /^PK/) {
		$log->warn("Font archive is not a zip file");
		return $fonts;
	}
	my $file = File::Temp->new(SUFFIX => '.zip');
	binmode($file);
	print $file $content;
	close($file);

	my $zip = Archive::Zip->new();
	if($zip->read($file->filename) != AZ_OK) {
		$log->warn("Unable to read font archive");
		return $fonts;
	}
	for my $member ($zip->members()) {
		my $name = $member->fileName();
		next if $name !~ m{^[^/\\]+\.ttf$}i;
		if($member->uncompressedSize() > $MAX_FONT) {
			$log->warn("Ignoring too large font $name");
			next;
		}
		my ($data, $status) = $member->contents();
		_addFont($fonts, $name, $data) if $status == AZ_OK && defined($data);
		last if keys(%$fonts) >= $MAX_FONTS;
	}
	return $fonts;
}

sub _addFont {
	my ($fonts, $file, $data) = @_;

	# TrueType or OpenType, anything else can't be used as a font
	return if $data !~ /^(?:\x00\x01\x00\x00|true|OTTO)/;
	my $name = eval { _fullName($data) };
	$fonts->{$file} = { 'name' => defined($name) && $name ne '' ? $name : $file, 'data' => $data };
}

# The full name from the font's name table, such as "Arial Bold".
sub _fullName {
	my $data = shift;

	my $tables = unpack('n', substr($data, 4, 2));
	for my $i (0 .. $tables - 1) {
		my ($tag, undef, $offset, $length) = unpack('a4NNN', substr($data, 12 + 16 * $i, 16));
		next if $tag ne 'name';
		my (undef, $count, $strings) = unpack('nnn', substr($data, $offset, 6));
		my $fallback = undef;
		for my $j (0 .. $count - 1) {
			my ($platform, undef, $language, $id, $size, $start) = unpack('n6', substr($data, $offset + 6 + 12 * $j, 12));
			next if $id != 4;
			my $value = substr($data, $offset + $strings + $start, $size);
			if($platform == 3 && $language == 0x409) {
				return pack('U*', unpack('n*', $value));
			}elsif($platform == 1 && $value =~ /^[\x20-\x7e]+$/) {
				$fallback = $value;
			}
		}
		return $fallback;
	}
	return undef;
}

1;

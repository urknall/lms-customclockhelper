#    Copyright (c) 2009 Erland Isaksson (erland_i@hotmail.com)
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
package Plugins::CustomClockHelper::StyleSettings;

use strict;
use base qw(Plugins::CustomClockHelper::BaseSettings);

use File::Basename;
use File::Next;

use Slim::Utils::Log;
use Slim::Utils::Prefs;
use Slim::Utils::Misc;
use Slim::Utils::Strings;

use Data::Dumper;
use JSON::XS;

my $prefs = preferences('plugin.customclockhelper');
my $log   = logger('plugin.customclockhelper');

my $plugin; # reference to main plugin

sub getHashResult {
	my ($request, $key) = @_;
	return {} if !defined($request);
	my $result = $request->getResult($key);
	return ref($result) eq 'HASH' ? $result : {};
}

sub getArrayResult {
	my ($request, $key) = @_;
	return [] if !defined($request);
	my $result = $request->getResult($key);
	return ref($result) eq 'ARRAY' ? $result : [];
}

# Builds the logotype/icon combobox options for a custom-item infotype
# result. Scalar entries offer their own key as the option (e.g. a result of
# `logoURL => "/image/logo.png"` should offer "logoURL", not the URL value);
# hash entries offer whichever of their own keys look like an icon/logo/url
# attribute.
sub getIconLogoOptions {
	my $infoTypeResult = shift;
	my %hashValues = ();
	if(ref($infoTypeResult) eq 'HASH') {
		for my $key (keys %$infoTypeResult) {
			my $entry = $infoTypeResult->{$key};
			if(!ref($entry)) {
				$hashValues{$key} = 1;
			}elsif(ref($entry) eq 'HASH') {
				for my $attr (keys %$entry) {
					if(lc($attr) =~ /^icon/ || lc($attr) =~ /icon$/ || lc($attr) =~ /^logo/ || lc($attr) =~ /logo$/ || lc($attr) =~ /url$/) {
						$hashValues{$attr} = 1;
					}
				}
			}
		}
	}
	my @values = ();
	for my $entry (keys %hashValues) {
		push @values,{id=>$entry,name=>$entry};
	}
	return \@values;
}

sub new {
	my $class = shift;
	$plugin   = shift;

	$class->SUPER::new($plugin,1);
}

sub name {
	return 'PLUGIN_CUSTOMCLOCKHELPER';
}

sub page {
	return 'plugins/CustomClockHelper/settings/stylesettings.html';
}

sub currentPage {
	my ($class, $client, $params) = @_;
	if(defined($params->{'pluginCustomClockHelperStyle'})) {
		return Slim::Utils::Strings::string('PLUGIN_CUSTOMCLOCKHELPER_STYLESETTINGS')." ".$params->{'pluginCustomClockHelperStyle'};
	}else {
		return Slim::Utils::Strings::string('PLUGIN_CUSTOMCLOCKHELPER_STYLESETTINGS')." ".Slim::Utils::Strings::string('SETUP_PLUGIN_CUSTOMCLOCKHELPER_NEWSTYLE');
	}
}

sub pages {
	my ($class, $client, $params) = @_;
	my @pages = ();
	my ($styles, undef, $localKeys) = Plugins::CustomClockHelper::Plugin::getStyles();

	my $galleryicon = 0;
	my $request = Slim::Control::Request::executeRequest(undef,['can','gallery','random','?']);
	my $result = $request->getResult("_can");
	if($result) {
		$galleryicon = 1
	}

	my $sdtnew = 0;
	$request = Slim::Control::Request::executeRequest(undef,['can','sdtVersion','?']);
	$result = $request->getResult("_can");
	if($result) {
		$sdtnew = 1
	}

	my $sdtold = 0;
	$request = Slim::Control::Request::executeRequest(undef,['can','SuperDateTime','?']);
	$result = $request->getResult("_can");
	if($result) {
		$sdtold = 1
	}

	my $songinfo = 0;
	$request = Slim::Control::Request::executeRequest(undef,['can','songinfoitems','?']);
	$result = $request->getResult("_can");
	if($result) {
		$songinfo = 1
	}

	my %page = (
		'name' => Slim::Utils::Strings::string('PLUGIN_CUSTOMCLOCKHELPER_STYLESETTINGS')." ".Slim::Utils::Strings::string('SETUP_PLUGIN_CUSTOMCLOCKHELPER_NEWSTYLE'),
		'page' => page(),
		'action' => 'new',
	);
	push @pages,\%page;
	for my $key (keys %$styles) {
		my $styleItems = ref($styles->{$key}) eq 'HASH' && ref($styles->{$key}->{'items'}) eq 'ARRAY' ? $styles->{$key}->{'items'} : [];
		my $enabled = 1;
		for my $item (@$styleItems) {
			next if ref($item) ne 'HASH' || !defined($item->{'itemtype'}) || ref($item->{'itemtype'});
			if($item->{'itemtype'} eq 'galleryicon' && !$galleryicon) {
				$enabled = 0;
			}elsif(($item->{'itemtype'} =~ /^sdtstock/ || $item->{'itemtype'} =~ /^sdtmisc/ || $item->{'itemtype'} =~ /^sdtsport/ || $item->{'itemtype'} =~ /^sdttext/ || $item->{'itemtype'} =~ /^sdtweather/) && !$sdtnew) {
				$enabled = 0;
			}elsif($item->{'itemtype'} =~ /^songinfo/ && !$songinfo) {
				$enabled = 0;
			}elsif($item->{'itemtype'} =~ /^sdticon/ && !$sdtold) {
				$enabled = 0;
			} 
		}
		if($enabled) {
			my %page = (
				'name' => Slim::Utils::Strings::string('PLUGIN_CUSTOMCLOCKHELPER_STYLESETTINGS')." ".$key,
				'page' => page()."?style=".escape($key),
				'group' => $localKeys->{$key} ? 'own' : 'online',
			);
			push @pages,\%page;
		}
	}
	return \@pages;
}

sub handler {
	my ($class, $client, $params) = @_;

	my $style = undef;
	if(defined($params->{'saveSettings'})) {
		$style = saveHandler($class, $client, $params);
	}elsif(defined($params->{'style'})) {
		$style = Plugins::CustomClockHelper::Plugin->getStyle($params->{'style'});
	}
	$style = Plugins::CustomClockHelper::Fonts::normalizeStyle($style) if defined($style);

	my @properties = ();
	if(defined($style)) {
		for my $property (keys %$style) {
			if($property ne "items") {
				my %p = (
					'id' => $property,
					'value' => $style->{$property}
				);
				push @properties,\%p;
			}
		}
	}

	my @availableProperties = qw(name models contributors background backgroundtype backgrounddynamic clockposx clockposy fonturl);
	foreach my $availableProperty (@availableProperties) {
		my $found = 0;
		foreach my $property (@properties) {
			if($property->{'id'} eq $availableProperty) {
				$found = 1;
				last;
			}
		}
		if(!$found) {
			my %p = (
				'id' => $availableProperty,
				'value' => '',
			);
			push @properties,\%p;
		}
	}	
	foreach my $item (@properties) {
		my $token = 'SETUP_PLUGIN_CUSTOMCLOCKHELPER_STYLEPROP_'.uc($item->{'id'});
		if(Slim::Utils::Strings::stringExists($token)) {
			$item->{'label'} = Slim::Utils::Strings::string($token);
		}
		if($item->{'id'} =~ /^models$/) {
			$item->{'type'} = 'checkboxes';
			my @values;
			foreach my $value (qw(controller radio touch jivelite800x480 jivelite720x1280)) {
				my %v = (
					'value' => $value
				);
				my $currentValues = undef;
				if(ref($item->{'value'}) eq 'ARRAY') {
					$currentValues = $item->{'value'};
				}else {
					my @empty = ();
					$currentValues = \@empty;
				}
				
				foreach my $currentValue (@$currentValues) {
					if($currentValue eq $value) {
						$v{'selected'} = 1;
					}
				}
				push @values,\%v;
			}
			$item->{'values'} = \@values;
		}elsif($item->{'id'} =~ /^backgroundtype$/) {
			$item->{'type'} = 'optionalsinglelist';
			my @values = ();
			push @values,{id=>'black',name=>'black'};				
			push @values,{id=>'white',name=>'white'};				
			push @values,{id=>'lightgray',name=>'lightgray'};				
			push @values,{id=>'gray',name=>'gray'};				
			push @values,{id=>'darkgray',name=>'darkgray'};				
			$item->{'values'} = \@values;
		}elsif($item->{'id'} =~ /^backgrounddynamic$/) {
			$item->{'type'} = 'singlelist';
			my @values = ();
			push @values,{id=>'false',name=>'false'};				
			push @values,{id=>'true',name=>'true'};				
			$item->{'values'} = \@values;
		}
	}

	@properties = sort { 		
		if($a->{'id'} eq 'name') {
			return -1;
		}elsif($b->{'id'} eq 'name') {
			return 1;
		}elsif($a->{'id'} eq 'contributors') {
			return -1;
		}elsif($b->{'id'} eq 'contributors') {
			return 1;
		}elsif($a->{'id'} eq 'models') {
			return -1;
		}elsif($b->{'id'} eq 'models') {
			return 1;
		}elsif($a->{'id'} eq 'mode') {
			return -1;
		}elsif($b->{'id'} eq 'mode') {
			return 1;
		}else {
			return $a->{'id'} cmp $b->{'id'};
		}
	} @properties;

	my @availableItems = ();
	my $id = 1;
	if(defined($style) && ref($style->{'items'}) eq 'ARRAY') {
		my $items = $style->{'items'};
		for my $item (@$items) {
			$item = {} if ref($item) ne 'HASH';
			my $entry = {
				'id' => $id
			};
			if($item->{'itemtype'} =~ /sdttext$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'period'} ne ""?$item->{'period'}.":":"").$item->{'sdtformat'};
			}elsif($item->{'itemtype'} =~ /^sdtsporttext$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'sport'} ne ""?$item->{'sport'}.":":"").($item->{'sdtformat'} ne ""?$item->{'sdtformat'}:"");
			}elsif($item->{'itemtype'} =~ /^sdtsporticon$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'sport'} ne ""?$item->{'sport'}.":":"").($item->{'logotype'} ne ""?$item->{'logotype'}:"");
			}elsif($item->{'itemtype'} =~ /^sdtstocktext$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'stock'} ne ""?$item->{'stock'}.":":"").($item->{'sdtformat'} ne ""?$item->{'sdtformat'}:"");
			}elsif($item->{'itemtype'} =~ /^sdtstockicon$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'stock'} ne ""?$item->{'stock'}.":":"").($item->{'logotype'} ne ""?$item->{'logotype'}:"");
			}elsif($item->{'itemtype'} =~ /^sdtweathertext$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'period'} ne ""?$item->{'period'}.":":"").($item->{'sdtformat'} ne ""?$item->{'sdtformat'}:"");
			}elsif($item->{'itemtype'} =~ /^sdtweathericon$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'period'} ne ""?$item->{'period'}.":":"").($item->{'logotype'} ne ""?$item->{'logotype'}:"");
			}elsif($item->{'itemtype'} =~ /^sdtmisctext$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'infotype'} ne ""?$item->{'infotype'}.":":"").($item->{'sdtformat'} ne ""?$item->{'sdtformat'}:"");
			}elsif($item->{'itemtype'} =~ /^sdtmiscicon$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'infotype'} ne ""?$item->{'infotype'}.":":"").($item->{'logotype'} ne ""?$item->{'logotype'}:"");
			}elsif($item->{'itemtype'} =~ /^plugintext$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'infotype'} ne ""?$item->{'infotype'}.":":"").($item->{'format'} ne ""?$item->{'format'}:"");
			}elsif($item->{'itemtype'} =~ /^pluginicon$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'infotype'} ne ""?$item->{'infotype'}.":":"").($item->{'logotype'} ne ""?$item->{'logotype'}:"");
			}elsif($item->{'itemtype'} =~ /^rsstext$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'format'} ne ""?$item->{'format'}.":":"").($item->{'url'} ne ""?$item->{'url'}:"");
			}elsif($item->{'itemtype'} =~ /^rssicon$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'url'} ne ""?$item->{'url'}:"");
			}elsif($item->{'itemtype'} =~ /^appleticon$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'icontype'} ne ""?$item->{'icontype'}.":":"").($item->{'image'} ne ""?$item->{'image'}:"");
			}elsif($item->{'itemtype'} =~ /^applettext$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".($item->{'texttype'} ne ""?$item->{'texttype'}.":":"").($item->{'text'} ne ""?$item->{'text'}:"");
			}elsif($item->{'itemtype'} =~ /text$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".$item->{'text'};
			}elsif($item->{'itemtype'} =~ /sdticon$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".$item->{'period'}.($item->{'logotype'} ne ""?$item->{'logotype'}:"");
			}elsif($item->{'itemtype'} =~ /sdtweathermapicon$/) {
				$entry->{'name'} = "Item #".$id." (".$item->{'itemtype'}."): ".$item->{'location'};
			}else {
				$entry->{'name'} = "Item #".$id." (".($item->{'itemtype'} || 'invalid').")";
			}
			push @availableItems,$entry;
			$id++;
		}
	}
	if($params->{'itemnew'}) {
		my $entry = {
			'id' => $id,
			'name' => "New item..."
		};
		$params->{'pluginCustomClockHelperStyleItemNo'} = $id;
		push @availableItems,$entry;
	}
	$params->{'pluginCustomClockHelperStyleItems'} = \@availableItems;

	my @itemproperties = ();
	if(defined($style) && ref($style->{'items'}) eq 'ARRAY' && $params->{'pluginCustomClockHelperStyleItemNo'}) {
		my $items = $style->{'items'};
		my $currentItem = ref($items->[$params->{'pluginCustomClockHelperStyleItemNo'}-1]) eq 'HASH' ? $items->[$params->{'pluginCustomClockHelperStyleItemNo'}-1] : {};
		if($params->{'itemtypechange'} && !$params->{'saveSettings'}) {
			# Another type was chosen in the form: show the fields of that type
			# with the values entered so far, without saving anything.
			$currentItem = { map { /^itemproperty_(.+)$/ && !ref($params->{$_}) ? ($1 => $params->{$_}) : () } keys %$params };
		}
		my $itemtype = $currentItem->{'itemtype'} || "timetext";
			for my $property (keys %$currentItem) {
				if($currentItem->{$property} ne "" && isItemTypeParameter($itemtype,$property)) {
					my %p = (
						'id' => $property,
						'value' => $currentItem->{$property}
					);
					push @itemproperties,\%p;
				}
			}
			my @availableProperties = getItemTypeParameters($itemtype);
		foreach my $availableProperty (@availableProperties) {
			my $found = 0;
			foreach my $property (@itemproperties) {
				if($property->{'id'} eq $availableProperty) {
					$found = 1;
					last;
				}
			}
			if(!$found) {
				my %p = (
					'id' => $availableProperty,
					'value' => '',
				);
				push @itemproperties,\%p;
			}
		}	
		foreach my $item (@itemproperties) {
			if($item->{'id'} =~ /color$/) {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				push @values,{id=>'white',name=>'white'};				
				push @values,{id=>'lightgray',name=>'lightgray'};				
				push @values,{id=>'gray',name=>'gray'};				
				push @values,{id=>'darkgray',name=>'darkgray'};				
				push @values,{id=>'lightred',name=>'lightred'};				
				push @values,{id=>'red',name=>'red'};				
				push @values,{id=>'darkred',name=>'darkred'};				
				push @values,{id=>'black',name=>'black'};				
				push @values,{id=>'lightyellow',name=>'lightyellow'};				
				push @values,{id=>'yellow',name=>'yellow'};				
				push @values,{id=>'darkyellow',name=>'darkyellow'};				
				push @values,{id=>'lightblue',name=>'lightblue'};				
				push @values,{id=>'blue',name=>'blue'};				
				push @values,{id=>'darkblue',name=>'darkblue'};				
				push @values,{id=>'lightgreen',name=>'lightgreen'};				
				push @values,{id=>'green',name=>'green'};				
				push @values,{id=>'darkgreen',name=>'darkgreen'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} eq 'sdtformat' &&  $itemtype =~ /^sdttext/) {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				if($currentItem->{'period'} !~ /^d\d+/) {
					push @values,{id=>'%1',name=>'Time'};				
					push @values,{id=>'%2',name=>'Date'};				
					push @values,{id=>'%y',name=>'Period Covered (ie Today)'};				
					push @values,{id=>'%e',name=>'Temperature (F)'};				
					push @values,{id=>'%v',name=>'Brief Forecast (ie Sunny)'};				
					push @values,{id=>'%E',name=>'Temperature (C)'};				
					push @values,{id=>'%t',name=>'Temperature (F)'};				
					push @values,{id=>'%T',name=>'Temperature (C)'};
					push @values,{id=>'%z',name=>'High/Low (F)'};				
					push @values,{id=>'%Z',name=>'High/Low (C)'};				
					push @values,{id=>'%a',name=>'Average High/Low (F)'};				
					push @values,{id=>'%A',name=>'Average High/Low (C)'};				
					push @values,{id=>'%c',name=>'Record High/Low (F)'};				
					push @values,{id=>'%C',name=>'Record High/Low (C)'};				
					push @values,{id=>'%g',name=>'Record High/Low Year'};				
					push @values,{id=>'%m',name=>'Dew Point (F)'};				
					push @values,{id=>'%M',name=>'Dew Point (C)'};				
					push @values,{id=>'%d',name=>'Dew Point (F)'};				
					push @values,{id=>'%D',name=>'Dew Point (C)'};				
					push @values,{id=>'%f',name=>'Feels-Like Temperature (F)'};				
					push @values,{id=>'%F',name=>'Feels-Like Temperature (C)'};				
					push @values,{id=>'%h',name=>'Humidity'};				
					push @values,{id=>'%H',name=>'Humidity'};				
					push @values,{id=>'%j',name=>'Wind Speed (mi/hr)'};				
					push @values,{id=>'%J',name=>'Wind Speed (km/hr)'};				
					push @values,{id=>'%K',name=>'Wind Speed (m/s)'};				
					push @values,{id=>'%w',name=>'Wind Speed (mi/hr)'};				
					push @values,{id=>'%W',name=>'Wind Speed (km/hr)'};				
					push @values,{id=>'%q',name=>'Wind Speed (kt/hr)'};				
					push @values,{id=>'%Q',name=>'Wind Speed (m/s)'};				
					push @values,{id=>'%x',name=>'Precipitation'};				
					push @values,{id=>'%l',name=>'Barometric Pressure (inHg)'};				
					push @values,{id=>'%p',name=>'Barometric Pressure (inHg)'};				
					push @values,{id=>'%L',name=>'Barometric Pressure (hPa)'};				
					push @values,{id=>'%P',name=>'Barometric Pressure (hPa)'};				
					push @values,{id=>'%s',name=>'Sunrise'};				
					push @values,{id=>'%S',name=>'Sunset'};				
					push @values,{id=>'%u',name=>'UV Index (Value)'};				
					push @values,{id=>'%U',name=>'UV Index (Text)'};				
					push @values,{id=>'%b',name=>'Past 24-hr Precip'};				
					push @values,{id=>'%B',name=>'Past 24-hr Snowfall'};
				}
				if($currentItem->{'period'} =~ /^d\d+/) {
					push @values,{id=>'%_3',name=>'dx Weekday'};
					push @values,{id=>'%!_3',name=>'dx Short Weekday'};
					push @values,{id=>'%_4',name=>'dx Date'};
					push @values,{id=>'%_5',name=>'dx High (F)'};
					push @values,{id=>'%_6',name=>'dx High (C)'};
					push @values,{id=>'%_7',name=>'dx Low (F)'};
					push @values,{id=>'%_8',name=>'dx Low (C)'};
					push @values,{id=>'%_9',name=>'dx Precip'};
					push @values,{id=>'%!_9',name=>'dx Precip (raw)'};
					push @values,{id=>'%_0',name=>'dx Condition'};
					push @values,{id=>'%_Pg',name=>'dx Grass Pollen Category'};
					push @values,{id=>'%!Pg',name=>'dx Grass Pollen Index'};
					push @values,{id=>'%_Pt',name=>'dx Tree Pollen Category'};
					push @values,{id=>'%!Pt',name=>'dx Tree Pollen Index'};
					push @values,{id=>'%_Pr',name=>'dx Ragweed Pollen Category'};
					push @values,{id=>'%!Pr',name=>'dx Ragweed Pollen Index'};
				}
				# Air Quality macros (global – from SDT replaceMacros, not period-specific)
				push @values,{id=>'%_aqI',name=>'Air Quality Index'};
				push @values,{id=>'%_aqC',name=>'Air Quality Category'};
				push @values,{id=>'%_aqCI',name=>'Air Quality Category Index'};
				push @values,{id=>'%_aqP',name=>'Air Quality Primary Pollutant'};
				push @values,{id=>'%_aqMg',name=>'Air Quality General Message'};
				push @values,{id=>'%_aqMs',name=>'Air Quality Sensitive Group Message'};
				push @values,{id=>'%_COn',name=>'CO Name'};
				push @values,{id=>'%_COp',name=>'CO Phrase'};
				push @values,{id=>'%_COm',name=>'CO Amount'};
				push @values,{id=>'%_COc',name=>'CO Category'};
				push @values,{id=>'%_COi',name=>'CO Category Index'};
				push @values,{id=>'%_NOn',name=>'NO2 Name'};
				push @values,{id=>'%_NOp',name=>'NO2 Phrase'};
				push @values,{id=>'%_NOm',name=>'NO2 Amount'};
				push @values,{id=>'%_NOc',name=>'NO2 Category'};
				push @values,{id=>'%_NOi',name=>'NO2 Category Index'};
				push @values,{id=>'%_O3n',name=>'O3 Name'};
				push @values,{id=>'%_O3p',name=>'O3 Phrase'};
				push @values,{id=>'%_O3m',name=>'O3 Amount'};
				push @values,{id=>'%_O3c',name=>'O3 Category'};
				push @values,{id=>'%_O3i',name=>'O3 Category Index'};
				push @values,{id=>'%_P1n',name=>'PM10 Name'};
				push @values,{id=>'%_P1p',name=>'PM10 Phrase'};
				push @values,{id=>'%_P1m',name=>'PM10 Amount'};
				push @values,{id=>'%_P1c',name=>'PM10 Category'};
				push @values,{id=>'%_P1i',name=>'PM10 Category Index'};
				push @values,{id=>'%_P2n',name=>'PM2.5 Name'};
				push @values,{id=>'%_P2p',name=>'PM2.5 Phrase'};
				push @values,{id=>'%_P2m',name=>'PM2.5 Amount'};
				push @values,{id=>'%_P2c',name=>'PM2.5 Category'};
				push @values,{id=>'%_P2i',name=>'PM2.5 Category Index'};
				push @values,{id=>'%_SOn',name=>'SO2 Name'};
				push @values,{id=>'%_SOp',name=>'SO2 Phrase'};
				push @values,{id=>'%_SOm',name=>'SO2 Amount'};
				push @values,{id=>'%_SOc',name=>'SO2 Category'};
				push @values,{id=>'%_SOi',name=>'SO2 Category Index'};
				$item->{'values'} = \@values;
			}elsif($item->{'id'} eq 'sdtformat' &&  $itemtype =~ /^sdtsporttext/) {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				push @values,{id=>'%homeTeam %homeScore - %awayTeam %awayScore (%gameTime)',name=>'%homeTeam %homeScore - %awayTeam %awayScore (%gameTime)'};				
				push @values,{id=>'%awayTeam %awayScore @ %homeTeam %homeScore (%gameTime)',name=>'%awayTeam %awayScore @ %homeTeam %homeScore (%gameTime)'};				
				push @values,{id=>'%homeTeam %homeScore - %awayTeam %awayScore',name=>'%homeTeam %homeScore - %awayTeam %awayScore'};				
				push @values,{id=>'%awayTeam %awayScore @ %homeTeam %homeScore',name=>'%awayTeam %awayScore @ %homeTeam %homeScore'};				
				push @values,{id=>'%awayTeam',name=>'%awayTeam'};				
				push @values,{id=>'%awayScore',name=>'%awayScore'};				
				push @values,{id=>'%homeTeam',name=>'%homeTeam'};				
				push @values,{id=>'%homeScore',name=>'%homeScore'};				
				push @values,{id=>'%gameTime',name=>'%gameTime'};				
				push @values,{id=>'%sport',name=>'%sport'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} eq 'sdtformat' &&  $itemtype =~ /^sdtmisc/) {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				if(defined($currentItem->{'infotype'}) && $currentItem->{'infotype'} ne "") {
					my $request = Slim::Control::Request::executeRequest($client,['SuperDateTime','misc']);
					my $result = getHashResult($request,"miscData");
					my %hashValues = ();
					if(ref($result->{$currentItem->{'infotype'}}) eq 'HASH') {
						my $infoTypeResult = $result->{$currentItem->{'infotype'}};
						for my $key (keys %$infoTypeResult) {
							my $entry=$infoTypeResult->{$key};
							if(ref($entry)) {
								for my $attr (keys %$entry) {
									$hashValues{$attr} = $entry->{$attr};
								}
							}
						}
						for my $entry (keys %hashValues) {
							push @values,{id=>'%'.$entry,name=>$entry." (".$hashValues{$entry}.")"};				
						}
					}
				}else {
					push @values,{id=>'%line1',name=>'line1'};				
					push @values,{id=>'%line2',name=>'line2'};				
				}
				$item->{'values'} = \@values;
			}elsif($item->{'id'} eq 'sdtformat' &&  $itemtype =~ /^sdtstocktext/) {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				push @values,{id=>'%name (%ticker) %lasttrade %change %pchange %volume',name=>'<Name> (<Ticker Symbol>) <Last trade> <Change> <Percent Change> <Volume>'};
				push @values,{id=>'%lastdate',name=>'Last trade date'};				
				push @values,{id=>'%volume',name=>'Volume'};				
				push @values,{id=>'%change',name=>'Change'};				
				push @values,{id=>'%pchange',name=>'Percent Change'};				
				push @values,{id=>'%name',name=>'Name'};				
				push @values,{id=>'%prevclose',name=>'Previous close'};				
				push @values,{id=>'%ticker',name=>'Ticker Symbol'};				
				push @values,{id=>'%open',name=>'Open'};				
				push @values,{id=>'%high',name=>'High'};				
				push @values,{id=>'%low',name=>'Low'};				
				push @values,{id=>'%lasttrade',name=>'Last trade'};				
				push @values,{id=>'%lasttime',name=>'Last trade time'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} eq 'sdtformat' &&  $itemtype =~ /^sdtweathertext/) {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				if($currentItem->{'period'} !~ /^d\d+/) {
					push @values,{id=>'%average_F',name=>'Average High/Low (F)'};				
					push @values,{id=>'%average_C',name=>'Average High/Low (C)'};				
					push @values,{id=>'%forecastTempF',name=>'High/Low (F)'};				
					push @values,{id=>'%forecastTempC',name=>'High/Low (C)'};				
					push @values,{id=>'%forecastType',name=>'Forecast type'};				
					push @values,{id=>'%forecastPrec',name=>'Precipitation'};				
					push @values,{id=>'%forecastTOD',name=>'Period Covered (ie Today)'};				
					push @values,{id=>'%record_F',name=>'Record High/Low (F)'};				
					push @values,{id=>'%record_C',name=>'Record High/Low (C)'};				
					push @values,{id=>'%record_year',name=>'Record High/Low Year'};				
					push @values,{id=>'%sunrise',name=>'Sunrise'};				
					push @values,{id=>'%sunset',name=>'Sunset'};				
					push @values,{id=>'%skyCondition',name=>'Brief Forecast (ie Sunny)'};				
					
					if(defined($currentItem->{'period'}) && $currentItem->{'period'} eq "-1") {
						push @values,{id=>'%wu_temperatureF',name=>'Temperature (F)'};				
						push @values,{id=>'%wu_temperatureC',name=>'Temperature (C)'};				
						push @values,{id=>'%temperatureF',name=>'Temperature (F)'};				
						push @values,{id=>'%temperatureC',name=>'Temperature (C)'};
						push @values,{id=>'%wu_dewpointF',name=>'Dew Point (F)'};				
						push @values,{id=>'%wu_dewpointC',name=>'Dew Point (C)'};				
						push @values,{id=>'%dewpointF',name=>'Dew Point (F)'};				
						push @values,{id=>'%dewpointC',name=>'Dew Point (C)'};				
						push @values,{id=>'%feelslikeF',name=>'Feels-Like Temperature (F)'};				
						push @values,{id=>'%feelslikeC',name=>'Feels-Like Temperature (C)'};				
						push @values,{id=>'%humidity',name=>'Humidity'};				
						push @values,{id=>'%wu_humidity',name=>'Humidity'};				
						push @values,{id=>'%wu_windspeed_mh',name=>'Wind Speed (mi/hr)'};				
						push @values,{id=>'%wu_windspeed_kh',name=>'Wind Speed (km/hr)'};				
						push @values,{id=>'%wu_windspeed_kth',name=>'Wind Speed (kt/hr)'};				
						push @values,{id=>'%wu_windspeed_ms',name=>'Wind Speed (m/s)'};				
						push @values,{id=>'%windspeed_mh',name=>'Wind Speed (mi/hr)'};				
						push @values,{id=>'%windspeed_kh',name=>'Wind Speed (km/hr)'};				
						push @values,{id=>'%windspeed_kth',name=>'Wind Speed (kt/hr)'};				
						push @values,{id=>'%windspeed_ms',name=>'Wind Speed (m/s)'};
						push @values,{id=>'%wu_pressureIN',name=>'Barometric Pressure (inHg)'};				
						push @values,{id=>'%pressureIN',name=>'Barometric Pressure (inHg)'};				
						push @values,{id=>'%wu_pressureMB',name=>'Barometric Pressure (hPa)'};				
						push @values,{id=>'%pressureMB',name=>'Barometric Pressure (hPa)'};				
						push @values,{id=>'%UVindexNum',name=>'UV Index (Value)'};				
						push @values,{id=>'%UVindexTxt',name=>'UV Index (Text)'};				
						push @values,{id=>'%rain',name=>'Past 24-hr Precip'};				
						push @values,{id=>'%snow',name=>'Past 24-hr Snowfall'};
					}
				}elsif($currentItem->{'period'} =~ /^d\d+/) {
					push @values,{id=>'%date',name=>'dx Date'};				
					push @values,{id=>'%day',name=>'dx Weekday'};				
					push @values,{id=>'%highC',name=>'dx High (C)'};				
					push @values,{id=>'%highF',name=>'dx High (F)'};				
					push @values,{id=>'%lowC',name=>'dx Low (C)'};				
					push @values,{id=>'%lowF',name=>'dx Low (F)'};				
					push @values,{id=>'%precip',name=>'dx Precip'};				
					push @values,{id=>'%condition',name=>'dx Condition'};				
				}
				$item->{'values'} = \@values;
			}elsif($item->{'id'} eq 'sport') {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				push @values,{id=>'MLB',name=>'Baseball (MLB)'};				
				push @values,{id=>'NFL',name=>'Football (NFL)'};				
				push @values,{id=>'NBA',name=>'Basketball (NBA)'};				
				push @values,{id=>'NHL',name=>'Hockey (NHL)'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} eq 'gamestatus') {
				$item->{'type'} = 'optionalsinglelist';
				my @values = ();
				push @values,{id=>'active',name=>'Active'};				
				push @values,{id=>'activeandfinal',name=>'Active or completed'};				
				push @values,{id=>'final',name=>'Completed'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^itemtype$/) {
				$item->{'type'} = 'singlelist';
				my @values = ();
				push @values,{id=>'text',name=>'text'};				
				push @values,{id=>'timeicon',name=>'timeicon'};
				push @values,{id=>'timetext',name=>'timetext'};				
				push @values,{id=>'tracktext',name=>'tracktext'};				
				push @values,{id=>'trackplayingtext',name=>'trackplayingtext'};				
				push @values,{id=>'trackstoppedtext',name=>'trackstoppedtext'};				
				push @values,{id=>'switchingtracktext',name=>'switchingtracktext'};				
				push @values,{id=>'switchingtrackplayingtext',name=>'switchingtrackplayingtext'};				
				push @values,{id=>'switchingtrackstoppedtext',name=>'switchingtrackstoppedtext'};				
				push @values,{id=>'alarmtimetext',name=>'alarmtimetext'};				
				push @values,{id=>'clockimage',name=>'clockimage'};				
				push @values,{id=>'hourimage',name=>'hourimage'};				
				push @values,{id=>'minuteimage',name=>'minuteimage'};				
				push @values,{id=>'secondimage',name=>'secondimage'};				
				push @values,{id=>'playstatusicon',name=>'playstatusicon'};				
				push @values,{id=>'shufflestatusicon',name=>'shufflestatusicon'};				
				push @values,{id=>'repeatstatusicon',name=>'repeatstatusicon'};				
				push @values,{id=>'alarmicon',name=>'alarmicon'};				
				push @values,{id=>'ratingicon',name=>'ratingicon'};				
				push @values,{id=>'ratingplayingicon',name=>'ratingplayingicon'};				
				push @values,{id=>'ratingstoppedicon',name=>'ratingstoppedicon'};				
				push @values,{id=>'wirelessicon',name=>'wirelessicon'};				
				push @values,{id=>'sleepicon',name=>'sleepicon'};				
				push @values,{id=>'batteryicon',name=>'batteryicon'};				
				push @values,{id=>'covericon',name=>'covericon'};				
				push @values,{id=>'coverplayingicon',name=>'coverplayingicon'};				
				push @values,{id=>'coverstoppedicon',name=>'coverstoppedicon'};				
				push @values,{id=>'covernexticon',name=>'covernexticon'};				
				push @values,{id=>'covernextplayingicon',name=>'covernextplayingicon'};				
				push @values,{id=>'covernextstoppedicon',name=>'covernextstoppedicon'};				
				push @values,{id=>'rotatingimage',name=>'rotatingimage'};				
				push @values,{id=>'elapsedimage',name=>'elapsedimage'};				
				push @values,{id=>'analogvumeter',name=>'analogvumeter'};				
				push @values,{id=>'digitalvumeter',name=>'digitalvumeter'};				
				push @values,{id=>'spectrummeter',name=>'spectrummeter'};				
				push @values,{id=>'appleticon',name=>'appleticon'};				
				push @values,{id=>'applettext',name=>'applettext'};				
				push @values,{id=>'pluginicon',name=>'pluginicon'};				
				push @values,{id=>'plugintext',name=>'plugintext'};				
				push @values,{id=>'imageicon',name=>'imageicon'};				
				push @values,{id=>'rssicon',name=>'rssicon'};				
				push @values,{id=>'rsstext',name=>'rsstext'};				
				my $request = Slim::Control::Request::executeRequest(undef,['can','gallery','random','?']);
				my $result = $request->getResult("_can");
				if($result) {
					my $request = Slim::Control::Request::executeRequest(undef,['can','gallery','favorites','?']);
					$result = $request->getResult("_can");
					if($result) {
						push @values,{id=>'galleryicon',name=>'galleryicon'};				
					}
				}
				$request = Slim::Control::Request::executeRequest(undef,['can','sdtMacroString','?']);
				$result = $request->getResult("_can");
				if($result) {
					push @values,{id=>'sdttext',name=>'sdttext'};				
				}
				$request = Slim::Control::Request::executeRequest(undef,['can','SuperDateTime','?']);
				$result = $request->getResult("_can");
				if($result) {
					push @values,{id=>'sdticon',name=>'sdticon'};				
				}
				$request = Slim::Control::Request::executeRequest(undef,['can','sdtVersion','?']);
				$result = $request->getResult("_can");
				if($result) {
					push @values,{id=>'sdtsporttext',name=>'sdtsporttext'};				
					push @values,{id=>'sdtstocktext',name=>'sdtstocktext'};				
					push @values,{id=>'sdtmisctext',name=>'sdtmisctext'};				
					push @values,{id=>'sdtmiscicon',name=>'sdtmiscicon'};				
					push @values,{id=>'sdtsporticon',name=>'sdtsporticon'};				
					push @values,{id=>'sdtstockicon',name=>'sdtstockicon'};				
					push @values,{id=>'sdtweathericon',name=>'sdtweathericon'};				
					push @values,{id=>'sdtweathertext',name=>'sdtweathertext'};				
					push @values,{id=>'sdtweathermapicon',name=>'sdtweathermapicon'};				
				}
				$request = Slim::Control::Request::executeRequest(undef,['can','songinfoitems','?']);
				$result = $request->getResult("_can");
				if($result) {
					push @values,{id=>'songinfoicon',name=>'songinfoicon'};				
				}
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^animate$/) {
				$item->{'type'} = 'singlelist';
				my @values = ();
				push @values,{id=>'true',name=>'true'};				
				push @values,{id=>'false',name=>'false'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^scrolling$/) {
				$item->{'type'} = 'singlelist';
				my @values = ();
				push @values,{id=>'false',name=>'false'};				
				push @values,{id=>'true',name=>'true'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^decodehtml$/) {
				$item->{'type'} = 'singlelist';
				my @values = ();
				push @values,{id=>'false',name=>'false'};				
				push @values,{id=>'true',name=>'true'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /dynamic$/) {
				$item->{'type'} = 'singlelist';
				my @values = ();
				push @values,{id=>'false',name=>'false'};				
				push @values,{id=>'true',name=>'true'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^period$/) {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				if($itemtype eq 'sdtweathericon' or $itemtype eq 'sdtweathertext') {
					push @values,{id=>'0-2',name=>'1-3'};				
					push @values,{id=>'d1-d5',name=>'d1-d5'};				
					push @values,{id=>'d1-d10',name=>'d1-d10'};				
				}
				push @values,{id=>'-1',name=>'C'};				
				push @values,{id=>'0',name=>'1'};				
				push @values,{id=>'1',name=>'2'};				
				push @values,{id=>'2',name=>'3'};				
				push @values,{id=>'d1',name=>'d1'};				
				push @values,{id=>'d2',name=>'d2'};				
				push @values,{id=>'d3',name=>'d3'};				
				push @values,{id=>'d4',name=>'d4'};				
				push @values,{id=>'d5',name=>'d5'};				
				push @values,{id=>'d6',name=>'d6'};				
				push @values,{id=>'d7',name=>'d7'};				
				push @values,{id=>'d8',name=>'d8'};				
				push @values,{id=>'d9',name=>'d9'};				
				push @values,{id=>'d10',name=>'d10'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^align$/) {
				$item->{'type'} = 'optionalsinglelist';
				my @values = ();
				push @values,{id=>'left',name=>'left'};				
				push @values,{id=>'center',name=>'center'};				
				push @values,{id=>'right',name=>'right'};				
				push @values,{id=>'top',name=>'top'};				
				push @values,{id=>'bottom',name=>'bottom'};				
				push @values,{id=>'top-left',name=>'top-left'};				
				push @values,{id=>'top-right',name=>'top-right'};				
				push @values,{id=>'bottom-left',name=>'bottom-left'};				
				push @values,{id=>'bottom-right',name=>'bottom-right'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} eq 'channels') {
				$item->{'type'} = 'optionalsinglelist';
				my @values = ();
				push @values,{id=>'left',name=>'left'};				
				push @values,{id=>'right',name=>'right'};				
				push @values,{id=>'left+right',name=>'left+right'};				
				push @values,{id=>'mono',name=>'mono'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^favorite$/) {
				$item->{'type'} = 'optionalsinglelist';
				my $request = Slim::Control::Request::executeRequest(undef,['gallery','favorites']);
				my $result = getArrayResult($request,"item_loop");
				my @values = ();
				for my $entry (@$result) {
					push @values,{id=>$entry->{'id'}, name=>$entry->{'title'}};
				}
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^logotype$/ &&  $itemtype eq 'sdtsporticon') {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				push @values,{id=>'logoURL',name=>'League logo'};				
				push @values,{id=>'homeLogoURL',name=>'Home team logo'};				
				push @values,{id=>'awayLogoURL',name=>'Away team logo'};				
				push @values,{id=>'homeLogoURLorlogoURL',name=>'Home team logo (or league logo)'};				
				push @values,{id=>'awayLogoURLorlogoURL',name=>'Away team logo (or league logo)'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^logotype$/ &&  $itemtype eq 'sdtstockicon') {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				push @values,{id=>'daychartURL',name=>'Daychart'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^logotype$/ &&  ($itemtype eq 'sdtweathericon' || $itemtype eq 'sdticon')) {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				push @values,{id=>'forecastIconURLSmall',name=>'Forecast icon'};
				push @values,{id=>'grassICON',name=>'Grass pollen icon'};
				push @values,{id=>'treeICON',name=>'Tree pollen icon'};
				push @values,{id=>'ragweedICON',name=>'Ragweed pollen icon'};
				if(defined($currentItem->{'period'}) && $currentItem->{'period'} eq '-1') {
					push @values,{id=>'aqCOicon',name=>'Air quality CO icon'};
					push @values,{id=>'aqNO2icon',name=>'Air quality NO2 icon'};
					push @values,{id=>'aqO3icon',name=>'Air quality O3 icon'};
					push @values,{id=>'aqPM10icon',name=>'Air quality PM10 icon'};
					push @values,{id=>'aqPM2.5icon',name=>'Air quality PM2.5 icon'};
					push @values,{id=>'aqSO2icon',name=>'Air quality SO2 icon'};
				}
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^icontype$/ &&  $itemtype eq 'appleticon') {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				push @values,{id=>'daylight',name=>'Daylight Clock image'};				
				push @values,{id=>'weather',name=>'Weather image'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^texttype$/ &&  $itemtype eq 'applettext') {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				push @values,{id=>'weather',name=>'Weather text'};				
				push @values,{id=>'texttime',name=>'Time as words'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^text$/ &&  $itemtype eq 'applettext') {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				if( defined($currentItem->{'texttype'}) && $currentItem->{'texttype'} eq 'weather') {
					push @values,{id=>'%description',name=>'Current condition'};				
					push @values,{id=>'%temp',name=>'Current temperature'};				
					push @values,{id=>'%humidity',name=>'Current humidity'};				
					push @values,{id=>'%observation_epoch',name=>'Observation time'};				

					push @values,{id=>'%dayName.1',name=>'Weekday today'};				
					push @values,{id=>'%highTemp.1',name=>'Highest temperature today'};				
					push @values,{id=>'%lowTemp.1',name=>'Lowest temperature today'};				
					push @values,{id=>'%dayName.2',name=>'Weekday tomorrow'};				
					push @values,{id=>'%highTemp.2',name=>'Highest temperature tomorrow'};				
					push @values,{id=>'%lowTemp.2',name=>'Lowest temperature tomorrow'};				
					push @values,{id=>'%dayName.3',name=>'Weekday day after tomorrow'};				
					push @values,{id=>'%highTemp.3',name=>'Highest temperature day after tomorrow'};				
					push @values,{id=>'%lowTemp.3',name=>'Lowest temperature day after tomorrow'};				

					push @values,{id=>'%scaletemp',name=>'Temperature scale C/F'};				
				}elsif( defined($currentItem->{'texttype'}) && $currentItem->{'texttype'} eq 'texttime') {
					push @values,{id=>'singlerow',name=>'Single row'};				
					push @values,{id=>'multirow',name=>'Multiple rows'};				
				}
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^image$/ &&  $itemtype eq 'appleticon') {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				if( defined($currentItem->{'icontype'}) && $currentItem->{'icontype'} eq 'daylight') {
					push @values,{id=>'/moon',name=>'Moon'};				
					push @values,{id=>'/earth/mercator',name=>'Mercator'};				
					push @values,{id=>'/earth/mercator-cloudless',name=>'Mercator cloudless'};				
					push @values,{id=>'/earth/peters',name=>'Peters'};				
					push @values,{id=>'/earth/peters-cloudless',name=>'Peters cloudless'};				
					push @values,{id=>'/earth/rectangular',name=>'Equirectangular'};				
					push @values,{id=>'/earth/rectangular-cloudless',name=>'Equirectangular cloudless'};				
					push @values,{id=>'/earth/mollweide',name=>'Mollweide'};				
					push @values,{id=>'/earth/mollweide-cloudless',name=>'Mollweide cloudless'};				
					push @values,{id=>'/earth/hemisphere',name=>'Hemisphere'};				
					push @values,{id=>'/earth/hemisphere-cloudless',name=>'Hemisphere cloudless'};				
					push @values,{id=>'/earth/hemispheredawn',name=>'Dawn'};				
					push @values,{id=>'/earth/hemispheredawn-cloudless',name=>'Dawn cloudless'};				
					push @values,{id=>'/earth/hemispheredusk',name=>'Dusk'};				
					push @values,{id=>'/earth/hemispheredusk-cloudless',name=>'Dusk cloudless'};				
					push @values,{id=>'/earth/hemispheredawnduskmoon',name=>'Dawn/dusk/moon'};				
					push @values,{id=>'/earth/hemispheredawnduskmoon-cloudless',name=>'Dawn/dusk/moon cloudless'};				
				}elsif( defined($currentItem->{'icontype'}) && $currentItem->{'icontype'} eq 'weather') {
					push @values,{id=>'icon',name=>'Today'};				
					push @values,{id=>'icon1',name=>'Later today'};				
					push @values,{id=>'skyicon1',name=>'Tonight'};				
					push @values,{id=>'icon2',name=>'Tomorrow'};				
					push @values,{id=>'skyicon2',name=>'Tomorrow Night'};				
					push @values,{id=>'icon3',name=>'Day after tomorrow'};				
					push @values,{id=>'skyicon3',name=>'The night day after tomorrow'};				
				}
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^logotype$/ &&  $itemtype eq 'sdtmiscicon') {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				if( defined($currentItem->{'infotype'}) && $currentItem->{'infotype'} ne "") {
					my $request = Slim::Control::Request::executeRequest($client,['SuperDateTime','misc']);
					my $result = getHashResult($request,"miscData");
					@values = @{ getIconLogoOptions($result->{$currentItem->{'infotype'}}) };
				}
				$item->{'values'} = \@values;
			}elsif($item->{'id'} eq 'format' &&  $itemtype eq 'plugintext') {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				if(defined($currentItem->{'infotype'}) && $currentItem->{'infotype'} ne "") {
					my $request = Slim::Control::Request::executeRequest($client,['customclock','customitems','category:'.$currentItem->{'infotype'}]);
					my $result = getHashResult($request,"items");
					my %hashValues = ();
					if(ref($result->{$currentItem->{'infotype'}}) eq 'HASH') {
						my $infoTypeResult = $result->{$currentItem->{'infotype'}};
						for my $key (keys %$infoTypeResult) {
							my $entry=$infoTypeResult->{$key};
							if(ref($entry)) {
								for my $attr (keys %$entry) {
									$hashValues{$attr} = $entry->{$attr};
								}
							}
						}
						for my $entry (keys %hashValues) {
							push @values,{id=>'%'.$entry,name=>$entry." (".$hashValues{$entry}.")"};				
						}
					}
				}
				$item->{'values'} = \@values;			
			}elsif($item->{'id'} =~ /^logotype$/ &&  $itemtype eq 'pluginicon') {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				if( defined($currentItem->{'infotype'}) && $currentItem->{'infotype'} ne "") {
					my $request = Slim::Control::Request::executeRequest($client,['customclock','customitems','category:'.$currentItem->{'infotype'}]);
					my $result = getHashResult($request,"items");
					@values = @{ getIconLogoOptions($result->{$currentItem->{'infotype'}}) };
				}
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^infotype$/ &&  $itemtype =~ /^sdtmisc/) {
				$item->{'type'} = 'optionalsinglecombobox';
				my $request = Slim::Control::Request::executeRequest($client,['SuperDateTime','misc']);
				my $result = getHashResult($request,"miscData");
				my @values = ();
				for my $entry (keys %$result) {
					push @values,{id=>$entry,name=>$entry};				
				}
				if(scalar(@values)==0) {
					push @values,{id=>'%getWeatherLong',name=>'getWeatherLong'};
				}
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^infotype$/ &&  $itemtype =~ /^plugin/) {
				$item->{'type'} = 'optionalsinglecombobox';
				my $request = Slim::Control::Request::executeRequest($client,['customclock','customitems']);
				my $result = getHashResult($request,"items");
				my @values = ();
				for my $entry (keys %$result) {
					push @values,{id=>$entry,name=>$entry};				
				}
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^location$/ &&  $itemtype eq 'sdtweathermapicon') {
				$item->{'type'} = 'optionalsinglelist';
				my $request = Slim::Control::Request::executeRequest($client,['SuperDateTime','wetmapURL']);
				my $result = getHashResult($request,"wetmapURL");
				my @values = ();
				for my $entry (keys %$result) {
					push @values,{id=>$entry, name=>$entry};
				}
				$item->{'values'} = \@values;
			}elsif($item->{'id'} =~ /^songinfomodule$/) {
				$item->{'type'} = 'singlelist';
				my $request = Slim::Control::Request::executeRequest(undef,['songinfomodules','type:image']);
				my $result = getArrayResult($request,"item_loop");
				my @values = ();
				for my $entry (@$result) {
					push @values,{id=>$entry->{'id'}, name=>$entry->{'name'}};
				}
				$item->{'values'} = \@values;
			}elsif($item->{'id'} eq 'text' && $itemtype eq 'timetext') {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				push @values,{id=>'%I1:%M',name=>'5:46'};				
				push @values,{id=>'%I:%M',name=>'05:46'};				
				push @values,{id=>'%I1:%M%p',name=>'5:46pm'};				
				push @values,{id=>'%H:%M',name=>'17:46'};				
				push @values,{id=>'%Y-%m-%d',name=>'2010-04-15'};				
				push @values,{id=>'%d1 %B',name=>'15 April'};				
				push @values,{id=>'%B',name=>'April'};				
				push @values,{id=>'%A %d1 %B',name=>'Wednesday 15 April'};				
				push @values,{id=>'%a %d1 %b',name=>'Wed 15 Apr'};				
				push @values,{id=>'%H:%M:%S',name=>'17:46:13'};				
				$item->{'values'} = \@values;
			}elsif($item->{'id'} eq 'text' && $itemtype eq 'timeicon') {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				push @values,{id=>'%S',name=>'Seconds, 60 frames (00-59)'};
				push @values,{id=>'%I',name=>'12 hour clock, 13 frames (00-12)'};
				push @values,{id=>'%H',name=>'24 hour clock, 24 frames (00-23)'};
				push @values,{id=>'%M',name=>'Minutes, 60 frames (00-59)'};
				push @values,{id=>'%d',name=>'Day of month, 32 frames (00-31)'};
				push @values,{id=>'%w',name=>'Weekday, 7 frames (Sun-Sat)'};
				push @values,{id=>'%m',name=>'Month, 13 frames (00-12)'};
				push @values,{id=>'%y',name=>'2 digit year, 100 frames (00-99)'};
				$item->{'values'} = \@values;
			}elsif($item->{'id'} eq 'text' && $itemtype eq 'alarmtimetext') {
				$item->{'type'} = 'optionalsinglecombobox';
				my @values = ();
				push @values,{id=>'%I1:%M',name=>'5:46'};				
				push @values,{id=>'%I:%M',name=>'05:46'};				
				push @values,{id=>'%I1:%M%p',name=>'5:46pm'};				
				push @values,{id=>'%H:%M',name=>'17:46'};				
				$item->{'values'} = \@values;
			}
		}
		@itemproperties = sort { 		
			if($a->{'id'} eq 'itemtype') {
				return -1;
			}elsif($b->{'id'} eq 'itemtype') {
				return 1;
			}elsif($a->{'id'} eq 'color') {
				return -1;
			}elsif($b->{'id'} eq 'color') {
				return 1;
			}elsif($a->{'id'} eq 'posx') {
				return -1;
			}elsif($b->{'id'} eq 'posx') {
				return 1;
			}elsif($a->{'id'} eq 'posy') {
				return -1;
			}elsif($b->{'id'} eq 'posy') {
				return 1;
			}else {
				return $a->{'id'} cmp $b->{'id'};
			}
		} @itemproperties;
		$params->{'pluginCustomClockHelperStyleItemProperties'} = \@itemproperties;
	}

	if(defined($style)) {
		$params->{'pluginCustomClockHelperStyle'} = Plugins::CustomClockHelper::Plugin::getStyleKey($style);
		$params->{'pluginCustomClockHelperPreview'} = getPreviewJSON($style);
		$params->{'pluginCustomClockHelperLabels'} = getLabelsJSON($style, \@itemproperties);
		if(grep { $_->{'id'} eq 'fontfile' } @itemproperties) {
			$params->{'pluginCustomClockHelperFonts'} = encodeForScript(Plugins::CustomClockHelper::Fonts::getFonts($style->{'fonturl'}));
		}
	}
	# Only the hands and the dial of an analog clock use the clock position. The
	# fields stay in the form, so values that are already there are kept.
	my @itemTypes = map { $_->{'value'} } grep { $_->{'id'} eq 'itemtype' } @itemproperties;
	push @itemTypes, map { $_->{'itemtype'} } grep { ref($_) eq 'HASH' } @{$style->{'items'}} if defined($style) && ref($style->{'items'}) eq 'ARRAY';
	if(!grep { defined($_) && /^(?:clock|hour|minute|second)image$/ } @itemTypes) {
		$_->{'hidden'} = 1 for grep { $_->{'id'} =~ /^clockpos[xy]$/ } @properties;
	}
	$params->{'pluginCustomClockHelperStyleProperties'} = \@properties;

	return $class->SUPER::handler($client, $params);
}

# Readable names for the item editor: every id that has a translation, the
# others are shown as they are.
sub getLabelsJSON {
	my ($style, $itemproperties) = @_;

	my @ids = map { "ui_$_" } qw(on custom customcolor auto newitem chooseitem none defaultfont fontmissing);
	push @ids, 'prop_font';
	push @ids, map { "group_$_" } qw(content position look advanced);
	push @ids, map { "typegroup_$_" } qw(time text weather music analog status meter sport other);
	push @ids, map { "align_$_" } qw(left center right top bottom top-left top-right bottom-left bottom-right);
	for my $property (@$itemproperties) {
		push @ids, "prop_".$property->{'id'};
		my $kind = { 'itemtype' => 'type', 'period' => 'period' }->{$property->{'id'}};
		if($kind && ref($property->{'values'}) eq 'ARRAY') {
			push @ids, map { $kind."_".$_->{'id'} } @{$property->{'values'}};
		}
	}
	if(ref($style->{'items'}) eq 'ARRAY') {
		push @ids, map { "type_".$_->{'itemtype'} } grep { ref($_) eq 'HASH' && $_->{'itemtype'} && !ref($_->{'itemtype'}) } @{$style->{'items'}};
	}

	my %labels = ();
	for my $id (@ids) {
		my $token = 'SETUP_PLUGIN_CUSTOMCLOCKHELPER_'.uc($id);
		$token =~ s/[^A-Z0-9_]/_/g;
		if(Slim::Utils::Strings::stringExists($token)) {
			$labels{$id} = Slim::Utils::Strings::string($token);
		}
	}
	return encodeForScript(\%labels) || '{}';
}

# The user's own styles for the Touch, for the previews on the first settings page.
sub getGallery {
	my ($styles, undef, $localKeys) = Plugins::CustomClockHelper::Plugin::getStyles();

	my @gallery = ();
	my @previews = ();
	for my $key (sort keys %$localKeys) {
		my $style = $styles->{$key};
		next if !grep { defined($_) && !ref($_) && $_ eq 'touch' } (ref($style->{'models'}) eq 'ARRAY' ? @{$style->{'models'}} : ());
		push @gallery, { 'name' => $key, 'page' => page()."?style=".escape($key) };
		push @previews, getPreview(Plugins::CustomClockHelper::Fonts::normalizeStyle($style));
	}
	return (\@gallery, encodeForScript(\@previews));
}

# Style data for the live preview on the style settings page.
sub getPreviewJSON {
	return encodeForScript(getPreview(shift)) || 'null';
}

sub getPreview {
	my $style = shift;

	my $preview = {
		'models' => ref($style->{'models'}) eq 'ARRAY' ? $style->{'models'} : [],
		'items' => ref($style->{'items'}) eq 'ARRAY' ? [ map { ref($_) eq 'HASH' ? $_ : {} } @{$style->{'items'}} ] : [],
	};
	for my $key (qw(background backgroundtype fonturl)) {
		$preview->{$key} = $style->{$key} if defined($style->{$key}) && !ref($style->{$key});
	}
	return $preview;
}

# JSON that is safe to embed inside a <script> element.
sub encodeForScript {
	my $data = shift;

	my $json = eval { JSON::XS->new->ascii->canonical->encode($data) };
	if($@ || !defined($json)) {
		$log->warn("Unable to encode data for the style page: $@");
		return undef;
	}
	$json =~ s/</\\u003c/g;
	$json =~ s/>/\\u003e/g;
	$json =~ s/&/\\u0026/g;
	return $json;
}

sub saveHandler {
	my ($class, $client, $params) = @_;

	my $style = {};
	my $styleName = $params->{'style'};
	my $oldStyleName = $styleName;
	my $name = $params->{'property_name'};
	if($params->{'delete'}) {
		Plugins::CustomClockHelper::Plugin->setStyle($client,$oldStyleName);
	}elsif($name) {
		my $itemId = $params->{'pluginCustomClockHelperStyleItemNo'};
		my $oldStyle = Plugins::CustomClockHelper::Plugin->getStyle($oldStyleName);
		if(defined($oldStyleName) && (!ref($oldStyle) || ref($oldStyle->{'items'}) ne 'ARRAY')) {
			$log->error("Unable to update missing or invalid style: $oldStyleName");
			return undef;
		}
		$oldStyle ||= { 'items' => [] };
		$oldStyle = Plugins::CustomClockHelper::Fonts::normalizeStyle($oldStyle);
		if(defined($itemId) && $itemId ne '' && ($itemId !~ /^\d+$/ || $itemId < 1 || $itemId > scalar(@{$oldStyle->{'items'}}) + 1 || ($params->{'itemdelete'} && $itemId > scalar(@{$oldStyle->{'items'}})))) {
			$log->error("Invalid style item number: $itemId");
			return undef;
		}
		if($itemId && $itemId>0) {
			my $items = $oldStyle->{'items'};
			if($params->{'itemdelete'}) {
				splice(@$items,$itemId-1,1);
				$style = $oldStyle;
				if(scalar(@$items)<$itemId) {
					$params->{'pluginCustomClockHelperStyleItemNo'} = $itemId-1;
				}
			} else {
				my $itemStyle = {};
				foreach my $property (keys %$params) {
					if($property =~ /^itemproperty_(.*)$/) {
						my $propertyId = $1;
						if($propertyId =~ /color$/) {
							my $value = $params->{'itemproperty_'.$propertyId};
							if($value =~ /^0x[0-9a-f]{2}[0-9a-f]{2}[0-9a-f]{2}$/i) {
								# No transparency by default
								$params->{'itemproperty_'.$propertyId} = $value."ff";
							}elsif($value =~ /^0x[0-9a-f]{2}[0-9a-f]{2}[0-9a-f]{2}[0-9a-f]{2}$/i) {
								# Do nothing we already have a valid hex value
							}elsif($value =~ /^[0-9a-f]{2}[0-9a-f]{2}[0-9a-f]{2}[0-9a-f]{2}$/i) {
								# add 0x prefix
								$params->{'itemproperty_'.$propertyId} = "0x".$value;
							}elsif($value =~ /^[0-9a-f]{2}[0-9a-f]{2}[0-9a-f]{2}$/i) {
								# No transparency by default
								# add 0x prefix
								$params->{'itemproperty_'.$propertyId} = "0x".$value."ff";
							}elsif($value ne "" && $value !~ /^(?:white|lightgray|gray|darkgray|black|lightred|red|darkred|lightyellow|yellow|darkyellow|lightblue|blue|darkblue|lightgreen|green|darkgreen)$/i) {
								$log->warn("Invalid color: $value");
								$params->{'itemproperty_'.$propertyId} = "";
							}
						}
						$itemStyle->{$propertyId} = $params->{'itemproperty_'.$propertyId};
					}
				}
				splice(@$items,$itemId-1,1,$itemStyle);
				$style->{'items'} = $items;
			}
		}else {
			$style->{'items'} = $oldStyle->{'items'};
		}
		if(!$params->{'itemdelete'}) {
			foreach my $property (keys %$params) {
				if($property =~ /^property_(.*)$/) {
					my $propertyId = $1;
					if($propertyId =~ /^models_(.*)$/) {
						my $model = $1;
						if(!defined($style->{'models'})) {
							my @empty = ();
							$style->{'models'} = \@empty;
						}
						my $models = $style->{'models'};
						push @$models,$model;
					}else {
						$style->{$propertyId} = $params->{'property_'.$propertyId};
					}
				}
			}
			# Missing when the page was opened before this setting existed
			$style->{'fonturl'} = $oldStyle->{'fonturl'} if !defined($style->{'fonturl'});
			$style->{'fonturl'} =~ s/^\s+|\s+$//g if defined($style->{'fonturl'});
			if(!exists $style->{'items'}) {
				my @empty = ();
				$style->{'items'} = \@empty;
			}
			if(!defined($style->{'models'})) {
				my @empty = ();
				$style->{'models'} = \@empty;
			}
			my $models = $style->{'models'};
			@$models = sort { $a cmp $b } @$models;
		}
		# Use the same canonical key builder as everywhere else instead of
		# a hand-built "name - fixed-checkbox-order" string, which can
		# diverge from getStyleKey()'s alphabetical order and break the
		# lookup above on the next save. Falls back to the unchanged
		# $oldStyleName when getStyleKey() can't build one yet (a per-item
		# save only submits itemproperty_* fields, so $style has no
		# name/models of its own here - that's fine, item saves never
		# rename anyway).
		my $canonicalStyleName = Plugins::CustomClockHelper::Plugin::getStyleKey($style);
		if(defined($canonicalStyleName)) {
			$styleName = $canonicalStyleName;
		}
		if($oldStyleName && $styleName ne $oldStyleName) {
			Plugins::CustomClockHelper::Plugin->renameAndSetStyle($client,$oldStyleName,$styleName,$style);
		}else {
			Plugins::CustomClockHelper::Plugin->setStyle($client,$styleName,$style);
		}
		return $style;	
	}
	return undef;
}

sub isItemTypeParameter {
	my $itemType = shift;
	my $parameter = shift;
	
	my @parameters = getItemTypeParameters($itemType);
	my %params;
	undef %params;
	for (@parameters) { $params{$_} = 1 }
	return $params{$parameter};
}

sub getItemTypeParameters {
	my $itemType = shift;

	my @parameters = getAppletItemTypeParameters($itemType);
	if($itemType =~ /text$/ && grep { $_ eq 'color' } @parameters) {
		# Handled by the plugin, see _expandShadows in Plugin.pm
		push @parameters, qw(shadowcolor shadowx shadowy);
	}
	return @parameters;
}

sub getAppletItemTypeParameters {
	my $itemType = shift;

	if($itemType eq 'sdttext') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime sdtformat period color posx posy width height align fonturl fontfile fontsize margin animate order);
	}elsif($itemType eq 'appleticon') {	
		return qw(itemtype icontype visibilitygroup visibilityorder visibilitytime framewidth framerate posx posy width height order image interval);
	}elsif($itemType eq 'applettext') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime texttype text interval color posx posy width align fonturl fontfile fontsize lineheight height margin animate order linelength line1fontsize line1height line2fontsize line2height line3fontsize line3height);
	}elsif($itemType eq 'imageicon') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime framewidth framerate posx posy width height order url interval clipx clipy clipwidth clipheight);
	}elsif($itemType eq 'sdtsporttext') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime sdtformat interval sport gamestatus noofrows scrolling color posx posy width align fonturl fontfile fontsize lineheight height margin animate order offset step);
	}elsif($itemType eq 'sdtsporticon') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy width height order logotype interval sport gamestatus offset step);
	}elsif($itemType eq 'sdtstocktext') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime sdtformat interval stock noofrows scrolling color posx posy width align fonturl fontfile fontsize lineheight height margin animate order offset step);
	}elsif($itemType eq 'sdtweathertext') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime sdtformat interval period noofrows scrolling color posx posy width align fonturl fontfile fontsize lineheight height margin animate order offset step);
	}elsif($itemType eq 'sdtweathericon') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy width height order framewidth framerate logotype interval period offset step);
	}elsif($itemType eq 'sdtmisctext') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime sdtformat interval infotype selected noofrows scrolling color posx posy width align fonturl fontfile fontsize lineheight height margin animate order offset step);
	}elsif($itemType eq 'sdtmiscicon') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy infotype width height order framewidth framerate logotype interval selected offset step);
	}elsif($itemType eq 'plugintext') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime format interval infotype selected noofrows scrolling color posx posy width align fonturl fontfile fontsize lineheight height margin animate order offset step linelength separator decodehtml);
	}elsif($itemType eq 'pluginicon') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy infotype width height order framewidth framerate logotype interval selected offset step);
	}elsif($itemType eq 'rsstext') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime format interval refreshinterval url noofrows scrolling color posx posy width align fonturl fontfile fontsize lineheight height margin animate order offset step linelength separator decodehtml);
	}elsif($itemType eq 'rssicon') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy url width height order framewidth framerate interval refreshinterval offset step);
	}elsif($itemType eq 'sdtstockicon') {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy width height order logotype interval stock);
	}elsif($itemType =~ /text$/) {	
		return qw(itemtype visibilitygroup visibilityorder visibilitytime text color posx posy width height align fonturl fontfile fontsize margin animate order lineheight linelength line1fontsize line1height line2fontsize line2height line3fontsize line3height);
	}elsif($itemType =~ /^cover/) {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy size align order);
	}elsif($itemType =~ /^elapsedimage$/) {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy dynamic width initialangle finalangle url.rotating url.playingrotating url.stoppedrotating url.slidingx url.playingslidingx url.stoppedslidingx url.clippingx url.playingclippingx url.stoppedclippingx);
	}elsif($itemType =~ /^rotatingimage$/) {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy dynamic speed url url.playing url.playingrotating url.stopped url.stoppedrotating);
	}elsif($itemType =~ /clockimage$/) {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy dynamic url url.hour url.minute url.second url.alarmhour url.alarmminute);
	}elsif($itemType =~ /image$/) {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy dynamic url);
	}elsif($itemType eq 'timeicon') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy width height order url url.background text);
	}elsif($itemType eq 'alarmicon') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy order framewidth framerate url url.set url.active url.snooze);
	}elsif($itemType =~ /^rating.*icon$/) {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy order framewidth framerate url.0 url.1 url.2 url.3 url.4 url.5);
	}elsif($itemType eq 'batteryicon') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy order framewidth framerate url url.NONE url.AC url.4 url.3 url.2 url.1 url.0 url.CHARGING);
	}elsif($itemType eq 'wirelessicon') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy order framewidth framerate url url.3 url.2 url.1 url.NONE url.ERROR url.SERVERERROR);
	}elsif($itemType eq 'sleepicon') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy order framewidth framerate url.ON url.OFF);
	}elsif($itemType eq 'playstatusicon') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy order framewidth framerate url.play url.stop url.pause);
	}elsif($itemType eq 'repeatstatusicon') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy order framewidth framerate url.song url.playlist);
	}elsif($itemType eq 'shufflestatusicon') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy order framewidth framerate url.songs url.albums);
	}elsif($itemType eq 'galleryicon') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy order width height interval favorite);
	}elsif($itemType eq 'sdticon') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy order framewidth framerate logotype width height period dynamic);
	}elsif($itemType eq 'sdtweathermapicon') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy order width height location interval clipx clipy clipwidth clipheight);
	}elsif($itemType eq 'songinfoicon') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy order width height songinfomodule interval);
	}elsif($itemType =~ /icon$/) {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy order framewidth framerate dynamic url);
	}elsif($itemType eq 'analogvumeter') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy width height order channels url);
	}elsif($itemType eq 'spectrummeter') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy width height order channels backgroundcolor capcolor barcolor attr.capHeight attr.capSpace attr.barsInBin attr.barWidth attr.barSpace attr.binSpace);
	}elsif($itemType eq 'digitalvumeter') {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime posx posy width height order channels url url.tickcap url.tickon url.tickoff);
	}else {
		return qw(itemtype visibilitygroup visibilityorder visibilitytime);
	}
}
# other people call us externally.
*escape   = \&URI::Escape::uri_escape_utf8;
		
1;

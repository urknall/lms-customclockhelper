#    Copyright (c) 2007 Erland Isaksson (erland_i@hotmail.com)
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

package Plugins::CustomClockHelper::BaseSettings;

use strict;
use base qw(Slim::Web::Settings);

use File::Basename;
use File::Next;

use Slim::Utils::Log;
use Slim::Utils::Prefs;
use Slim::Utils::Misc;

my $prefs = preferences('plugin.customclockhelper');
my $log   = logger('plugin.customclockhelper');

my $plugin; # reference to main plugin
my %subPages = ();

sub new {
	my $class = shift;
	$plugin   = shift;
	my $default = shift;

	if(!defined($default) || !$default) {
		if ($class->can('page') && $class->can('handler')) {
			if(UNIVERSAL::can("Slim::Web::Pages","addPageFunction")) {
				Slim::Web::Pages->addPageFunction($class->page, $class);
			}else {
				Slim::Web::HTTP::addPageFunction($class->page, $class);
			}
		}
	}else {
		$class->SUPER::new();
	}
	$subPages{$class->name()} = $class;
}

sub handler {
	my ($class, $client, $params) = @_;

	my %currentSubPages = ();
	my %subPageGroups = ();
	my %actions = ();
	for my $key (keys %subPages) {
		my $pages = $subPages{$key}->pages($client,$params);
		for my $page (@$pages) {
			if($page->{'action'}) {
				# Shown as a button instead of an entry in the list
				$actions{$page->{'action'}} = $page;
				next;
			}
			$currentSubPages{$page->{'name'}} = $page->{'page'};
			$subPageGroups{$page->{'name'}} = $page->{'group'} || 'general';
		}
	}
	$params->{'subpages'} = \%currentSubPages;
	# The user's own styles are listed first, so they aren't lost among all
	# the online styles.
	$params->{'subpagegroups'} = [
		grep { @{$_->{'names'}} }
		map {
			my $group = $_;
			{ 'id' => $group, 'names' => [ sort grep { $subPageGroups{$_} eq $group } keys %currentSubPages ] };
		} qw(own general online)
	];
	$params->{'subpage'} = $class->currentPage($client,$params);
	$params->{'subpageactions'} = [ map { { 'id' => $_, 'page' => $actions{$_}->{'page'} } } grep { $actions{$_} } qw(new import settings) ];
	($params->{'subpageaction'}) = grep { $actions{$_}->{'name'} eq $params->{'subpage'} } keys %actions;
	$params->{'licensemanager'} = 1; #Plugins::CustomClockHelper::Plugin::isPluginsInstalled($client,'LicenseManagerPlugin');
	#my $validateRequest = Slim::Control::Request::executeRequest($client,['licensemanager','validate','application:CustomClock']);
	$params->{'licensed'} = 1; #$validateRequest->getResult("result");
	return $class->SUPER::handler($client, $params);
}
		
1;

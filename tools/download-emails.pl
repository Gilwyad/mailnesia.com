#!/usr/bin/perl

# Script that takes a list of mailbox names as input from the command line.
# The script loops through the given names, and for each, downloads all their emails and saves them
# as separate files under a subdirectory named after the mailbox.

use strict;
use warnings;

use FindBin;
use lib "$FindBin::Bin/../lib";

use Compress::Snappy qw(decompress);
use File::Path qw(make_path);
use Mailnesia::Email;
use Mailnesia::SQL;

sub usage {
    die "Usage: $0 mailbox1 mailbox2 ...\n";
}

usage() unless @ARGV;

my $dbh = Mailnesia::SQL->connect()
    or die "Could not connect to the database\n";

my $email = Mailnesia::Email->new({ dbh => $dbh });

for my $mailbox (@ARGV) {
    usage() unless $mailbox =~ /^[-.+_a-z0-9]{1,30}$/i;

    my $emaillist = $email->get_full_emaillist($mailbox, 1000000);

    if (!ref $emaillist || ref $emaillist ne 'HASH') {
        warn "Could not fetch emails for mailbox '$mailbox': "
            . (defined $emaillist ? $emaillist : 'unknown error') . "\n";
        next;
    }

    make_path($mailbox) or die "Could not create directory '$mailbox': $!\n";

    for my $id (keys %{$emaillist}) {
        my $raw_email = decompress($emaillist->{$id}->{email});
        if (!defined $raw_email) {
            warn "Could not decompress email ID '$id'\n";
            next;
        }

        my $filename = "$mailbox/$id.eml";
        open my $file, '>:raw', $filename
            or die "Could not open '$filename' for writing: $!\n";
        print {$file} $raw_email;
        close $file
            or die "Could not close '$filename': $!\n";

        print "Saved $filename\n";
    }
}

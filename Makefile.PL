use ExtUtils::MakeMaker::CPANfile;
use File::ShareDir::Install;

use strict;
use warnings;
use utf8;

install_share 'share/';

WriteMakefile(
    NAME         => 'Coocook',
    AUTHOR       => 'Daniel Böhmer <post@daniel-boehmer.de>',
    LICENSE      => 'AGPL_3',
    VERSION_FROM => 'lib/Coocook.pm',
    EXE_FILES    => [ glob "script/*" ],
    PMLIBDIRS    => [ 'lib', 'root' ],
);

package MY;
use File::ShareDir::Install qw(postamble);

sub libscan {
    my ( $self, $path ) = @_;

    # mimic install layout of Module::Install::Catalyst
    $path =~ s{ ^ \Q$(INST_LIB)\E \K /root }{/Coocook/root}x;

    return $path;
}

sub init_PM {
    my $self = shift;

    $self->SUPER::init_PM(@_);    # files found by MakeMaker

    # mimic install layout of Module::Install::Catalyst,
    # single file not found by ExtUtils::MM_Unix->init_PM()
    $self->{PM}{'coocook.psgi'} = '$(INST_LIB)/Coocook/coocook.psgi';
}

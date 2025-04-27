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
    PMLIBDIRS    => [ 'lib', 'script' ],
    VERSION_FROM => 'lib/Coocook.pm',
);

package MY;
use File::ShareDir::Install qw(postamble);

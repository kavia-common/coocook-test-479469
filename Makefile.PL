use ExtUtils::MakeMaker::CPANfile;

use strict;
use warnings;
use utf8;

WriteMakefile(
    NAME         => 'Coocook',
    AUTHOR       => 'Daniel Böhmer <post@daniel-boehmer.de>',
    LICENSE      => 'AGPL_3',
    VERSION_FROM => 'lib/Coocook.pm',
);

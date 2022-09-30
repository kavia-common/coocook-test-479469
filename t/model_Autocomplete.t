use Test2::V0;

use Coocook::Model::Autocomplete;

use lib 't/lib/';
use TestDB;

plan(3);

my $db = TestDB->new;

ok my $autocomplete = Coocook::Model::Autocomplete->new( schema => $db );

subtest organizations_users => sub {
    is $autocomplete->organizations_users('foobar') => [];

    is $autocomplete->organizations_users('s') => bag {
        item hash { field name => 'other';    etc };
        item hash { field name => 'TestData'; etc };
    };
};

subtest users => sub {
    is $autocomplete->users('foobar') => [];

    is $autocomplete->users('o') => bag {
        item hash { field name => 'john_doe'; etc };
        item hash { field name => 'other';    etc };
    };
};

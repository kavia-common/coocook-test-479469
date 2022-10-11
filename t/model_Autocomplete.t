use Test2::V0;

use Coocook::Model::Autocomplete;

use lib 't/lib/';
use TestDB;

plan(3);

my $db = TestDB->new;

ok my $autocomplete = Coocook::Model::Autocomplete->new( schema => $db );

subtest organizations_users => sub {
    is $autocomplete->organizations_users('foobar') => [], "no matches";

    is $autocomplete->organizations_users('s') => bag {
        item hash { field name => 'other';    field type => 'user';         etc };
        item hash { field name => 'TestData'; field type => 'organization'; etc };
    },
      "matches of both types with type field";

    $db->resultset('Organization')->populate(
        [
            map +{
                owner_id       => 1,
                description_md => '',
                name           => $_,
                name_fc        => $_,
                display_name   => $_,
            },
            qw( _x x_ x y z )
        ]
    );

    is $autocomplete->organizations_users('x') => [
        hash { field name => 'x';  etc },    # complete match
        hash { field name => 'x_'; etc },    # match at start
        hash { field name => '_x'; etc },    # match anywhere
      ],
      "matches sorted by best match";
};

subtest users => sub {
    is $autocomplete->users('foobar') => [];

    is $autocomplete->users('o') => bag {
        item hash { field name => 'john_doe'; etc };
        item hash { field name => 'other';    etc };
    };
};

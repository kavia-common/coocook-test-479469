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
            qw(
              _x x_ x y z
              sort_c sort_a sort_b
            )
        ]
    );

    is $autocomplete->organizations_users('x') => [
        hash { field name => 'x';  etc },    # complete match
        hash { field name => 'x_'; etc },    # match at start
        hash { field name => '_x'; etc },    # match anywhere
      ],
      "matches sorted by best match";

    is $autocomplete->organizations_users('sort_') => [
        hash { field name => 'sort_a'; etc },
        hash { field name => 'sort_b'; etc },
        hash { field name => 'sort_c'; etc },
      ],
      "matches of equal priority sorted alphabetically";
};

subtest users => sub {
    is $autocomplete->users('foobar') => [];

    is $autocomplete->users('john_doe') => [
        {
            name         => 'john_doe',
            display_name => 'John Doe',
        }
      ],
      "format of a single user hash";

    $db->resultset('User')->populate(
        [
            map +{
                name          => $_,
                name_fc       => $_,
                display_name  => $_,
                email_fc      => $_,
                password_hash => $_,
            },
            qw(
              _x x_ x y z
              sort_c sort_a sort_b
              so%rt so\rt so_rt
            )
        ]
    );

    is $autocomplete->users('x') => [
        hash { field name => 'x';  etc },    # complete match
        hash { field name => 'x_'; etc },    # match at start
        hash { field name => '_x'; etc },
      ],
      "matches sorted by best match";

    is $autocomplete->users('sort_') => [
        hash { field name => 'sort_a'; etc },
        hash { field name => 'sort_b'; etc },
        hash { field name => 'sort_c'; etc },
      ],
      "matches of equal priority sorted alphabetically";

    for ( [ percent => '%' ], [ backslash => '\\' ], [ underscore => '_' ] ) {
        my ( $name, $symbol ) = @$_;

        is $autocomplete->users("o$symbol") => [
            hash { field name => "so${symbol}rt"; etc },    # but not sort_*
          ],
          "$name sign '$symbol' is escaped";
    }
};

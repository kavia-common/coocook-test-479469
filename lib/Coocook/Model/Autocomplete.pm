package Coocook::Model::Autocomplete;

# ABSTRACT: provide data to autocomplete HTML input elements

use Coocook::Base qw(Moose);

extends 'Catalyst::Model';

has schema => (
    is  => 'rw',
    isa => 'Coocook::Schema',
);

__PACKAGE__->meta->make_immutable;

# TODO this is called once per request. can we get $schema once for all?
sub ACCEPT_CONTEXT ( $self, $c, @args ) {
    $self->schema( $c->model('DB')->schema );

    return $self;
}

sub organizations_users ( $self, $search ) {
    defined $search or return;

    my $match_complete = $search;
    my $match_start    = "$search%";
    my $match_anywhere = "%$search%";

    my $organizations = $self->schema->resultset('Organization')->hri->search(
        [    # OR
            name         => { like => $match_anywhere },
            display_name => { like => $match_anywhere },
        ],
        {
            columns    => [ 'name', 'display_name' ],
            '+columns' => { type => \q('organization' AS type) },
        }
    );

    my $users = $self->schema->resultset('User')->hri->search(
        [    # OR
            name         => { like => $match_anywhere },
            display_name => { like => $match_anywhere },
        ],
        {
            columns    => [ 'name', 'display_name' ],
            '+columns' => { type => \q('user' AS type) },
        }
    );

    my $union = $organizations->union($users)->search(
        undef,
        {
            order_by => \[
                <<~SQL,
                CASE
                    WHEN name LIKE ? OR display_name LIKE ? THEN 1
                    WHEN name LIKE ? OR display_name LIKE ? THEN 2
                    WHEN name LIKE ? OR display_name LIKE ? THEN 3
                    ELSE "this should never happen" / 0
                END
                SQL
                ($match_complete) x 2,
                ($match_start) x 2,
                ($match_anywhere) x 2,
            ],
        }
    );

    return [ $union->all ];
}

sub users ( $self, $search ) {
    defined $search or return;

    my $match_complete = $search;
    my $match_start    = "$search%";
    my $match_anywhere = "%$search%";

    my $users = $self->schema->resultset('User')->search(
        [    # OR
            name         => { like => $match_anywhere },
            display_name => { like => $match_anywhere },
        ],
        {
            columns  => [ 'name', 'display_name' ],
            order_by => \[
                <<~SQL,
                CASE
                    WHEN name LIKE ? OR display_name LIKE ? THEN 1
                    WHEN name LIKE ? OR display_name LIKE ? THEN 2
                    WHEN name LIKE ? OR display_name LIKE ? THEN 3
                    ELSE "this should never happen" / 0
                END
                SQL
                ($match_complete) x 2,
                ($match_start) x 2,
                ($match_anywhere) x 2,
            ],
        }
    );

    return [ $users->hri->all ];
}

1;

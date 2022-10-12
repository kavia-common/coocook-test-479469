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

sub organizations_users ( $self, $search, $ignore = undef ) {
    defined $search or return;

    my @columns = qw( name display_name );

    my ($ignore_cond) =
      map {
            ref eq 'ARRAY' ? { name => { -not_in => $_ } }
          : defined        ? { name => { '!='    => $_ } }
          : undef
      } $ignore;

    my $organizations = $self->schema->resultset('Organization')->hri->search(
        $ignore_cond,
        {
            columns    => \@columns,
            '+columns' => { type => \q('organization' AS type) },
        }
    );

    my $users = $self->schema->resultset('User')->hri->search(
        $ignore_cond,
        {
            columns    => \@columns,
            '+columns' => { type => \q('user' AS type) },
        }
    );

    my $union = $organizations->union($users)->like_best_match( $search, \@columns );

    return [ $union->all ];
}

sub users ( $self, $search, $ignore = undef ) {
    defined $search or return;

    my @columns = qw( name display_name );

    my $users = $self->schema->resultset('User')->search(
        map(    # perltidy
            ref eq 'ARRAY' ? { name => { -not_in => $_ } }
            : defined      ? { name => { '!='    => $_ } }
            : undef,
            $ignore
        ),
        { columns => \@columns }
    );

    return [ $users->like_best_match( $search, \@columns )->hri->all ];
}

1;

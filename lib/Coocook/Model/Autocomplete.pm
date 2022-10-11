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

    my @columns = qw( name display_name );

    my $organizations = $self->schema->resultset('Organization')->hri->search(
        undef,
        {
            columns    => \@columns,
            '+columns' => { type => \q('organization' AS type) },
        }
    );

    my $users = $self->schema->resultset('User')->hri->search(
        undef,
        {
            columns    => \@columns,
            '+columns' => { type => \q('user' AS type) },
        }
    );

    my $union = $organizations->union($users)->like_best_match( $search, \@columns );

    return [ $union->all ];
}

sub users ( $self, $search ) {
    defined $search or return;

    my @columns = qw( name display_name );

    my $users = $self->schema->resultset('User')->hri->search( undef, { columns => \@columns } );

    return [ $users->like_best_match( $search, \@columns )->all ];
}

1;

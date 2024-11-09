package Coocook::Schema::ResultSet;

# ABSTRACT: base class for all ResultSet classes

use Coocook::Base qw( Moose MooseX::NonMoose );

use Carp;

our @CARP_NOT;

extends 'DBIx::Class::ResultSet';

__PACKAGE__->load_components(
    qw<
      +Coocook::Schema::Component::ProxyMethods
      Helper::ResultSet::CorrelateRelationship
      Helper::ResultSet::IgnoreWantarray
      Helper::ResultSet::Me
      Helper::ResultSet::OneRow
      Helper::ResultSet::Random
      Helper::ResultSet::SetOperations
      Helper::ResultSet::Shortcut::Prefetch
      Helper::ResultSet::Shortcut::ResultsExist
      Helper::ResultSet::Shortcut::HRI
    >
);

# discourage use of first(), except for Catalyst::Auth::Store::DBIC (upstream code)
before first => sub {
    if ( my $caller = caller(2) ) {
        return if $caller eq 'Catalyst::Authentication::Store::DBIx::Class::User';
    }

    local @CARP_NOT = 'Class::MOP::Method::Wrapped';

    croak "You probably want next(), one_row() or single()";
};

__PACKAGE__->meta->make_immutable;

# from https://metacpan.org/pod/release/MSTROUT/DBIx-Class-0.08100/lib/DBIx/Class/Manual/Cookbook.pod#SELECT-COUNT(DISTINCT-colname)
sub count_distinct ( $self, $column ) {
    return $self->search( undef, { columns => { count => { COUNT => { DISTINCT => $column } } } } )
      ->hri->one_row->{count};
}

=head2 find_related( @rel, @args )

Same concept as L<DBIx::Class::Relationship::Base#find_related>
but for C<ResultSet> objects.

=cut

sub find_related ( $self, $rel, @args ) {
    $self->search_related($rel)->find(@args);
}

=head2 only_id_col($id_column_name?)

Returns new resultset with only the column 'id' selected.

=cut

sub only_id_col ( $self, $id_column_name = 'id' ) {
    return $self->search( undef, { columns => [$id_column_name] } );
}

# Check if DBIx::Class::Storage::DBI::Cursor already has a statement handle
sub assert_no_sth ($self) {
    defined( $self->cursor->{sth} ) and croak "Statement already running";
}

=head2 $rs->like_best_match( $search_string, \@columns )

Search for rows that have any of C<@columns> C<ILIKE> C<$search_string>
(case-insensitively!) and order results by

=over 4

=item 1.

complete match in any column

=item 2.

match at the start of any column

=item 3.

match anywhere in any column

=item 4.

alphabetically by C<@columns> in given order

=back

=cut

sub like_best_match {
    my ( $self, $search, $columns ) = @_;

    my $sqlt_type = $self->result_source->storage->sqlt_type;
    my $ILIKE     = {
        'SQLite'     => 'LIKE',    # has no ILIKE operator, is case-insensitively anyway
        'PostgreSQL' => 'ILIKE',
    }->{$sqlt_type}
      || die "unexpected database type: " . $sqlt_type;

    for ($search) {                # escape special characters
        s/\\/\\\\/g;
        s/%/\\%/g;
        s/_/\\_/g;
    }

    my $match_complete = $search;
    my $match_start    = "$search%";
    my $match_anywhere = "%$search%";

    my $columns_like = join ' OR ', map { qq($_ $ILIKE ? ESCAPE '\\') } @$columns;

    return $self->search(
        [    # OR
            map +{ $_ => \[ qq($ILIKE ? ESCAPE '\\'), $match_anywhere ] }, @$columns
        ],
        {
            order_by => [
                \[
                    <<~SQL,
                    CASE
                        WHEN $columns_like THEN 1
                        WHEN $columns_like THEN 2
                        WHEN $columns_like THEN 3
                        ELSE NULL -- PostgreSQL calculates this for all rows, even not matching at all
                    END
                    SQL
                    map { ($_) x @$columns } ( $match_complete, $match_start, $match_anywhere )
                ],
                @$columns    # fallback: alphabetically
            ],
        }
    );
}

1;

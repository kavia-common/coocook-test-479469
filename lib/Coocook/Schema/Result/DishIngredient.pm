package Coocook::Schema::Result::DishIngredient;

use Coocook::Base qw(Moose);

extends 'Coocook::Schema::Result';

__PACKAGE__->load_components(
    qw<
      Ordered
      +Coocook::Schema::Component::Result::Ingredient
    >
);

__PACKAGE__->table('dish_ingredients');

__PACKAGE__->add_columns(
    id         => { data_type => 'integer', is_auto_increment => 1 },
    position   => { data_type => 'integer', default_value     => 1 },
    dish_id    => { data_type => 'integer' },
    prepare    => { data_type => 'boolean' },
    article_id => { data_type => 'integer' },
    unit_id    => { data_type => 'integer' },
    value      => { data_type => 'real' },
    comment    => { data_type => 'text' },
    item_id    => { data_type => 'integer', is_nullable => 1 },    # from purchase list
);

__PACKAGE__->set_primary_key('id');

__PACKAGE__->position_column('position');
__PACKAGE__->grouping_column( [ 'dish_id', 'prepare' ] );

__PACKAGE__->belongs_to( article => 'Coocook::Schema::Result::Article', 'article_id' );
__PACKAGE__->belongs_to( dish    => 'Coocook::Schema::Result::Dish',    'dish_id' );
__PACKAGE__->belongs_to( unit    => 'Coocook::Schema::Result::Unit',    'unit_id' );

__PACKAGE__->might_have(
    article_unit => 'Coocook::Schema::Result::ArticleUnit',
    {
        'foreign.article_id' => 'self.article_id',
        'foreign.unit_id'    => 'self.unit_id',
    },
    {
        is_foreign_key_constraint => 0,
        cascade_delete            => 0,
    }
);

__PACKAGE__->belongs_to(
    item => 'Coocook::Schema::Result::Item',
    'item_id', { on_delete => 'SET NULL' }
);

__PACKAGE__->has_many(
    other_ingredients_on_item => 'Coocook::Schema::Result::DishIngredient',
    sub ($args) {
        return {
            "$args->{foreign_alias}.id"      => { '!='   => { -ident => "$args->{self_alias}.id" } },
            "$args->{foreign_alias}.item_id" => { -ident => "$args->{self_alias}.item_id" },
        };
    }
);

__PACKAGE__->meta->make_immutable;

sub assign_to_purchase_list ( $self, $list_id, $ucg = undef ) {
    my $item;

    $self->txn_do(
        sub {
            $item = $self->result_source->schema->resultset('Item')->add_or_create(
                purchase_list_id => $list_id,
                article_id       => $self->article_id,
                unit_id          => $self->unit_id,
                value            => $self->value,
                ucg              => $ucg,
            );

            $self->update( { item_id => $item->id } );
        }
    );

    return $item;
}

=head2 delete_update_item()

Returns C<Result::Item> if still existing, otherwise empty list.

=cut

sub delete_update_item ( $self, $ucg = undef ) {
    $self->txn_do(
        sub {
            $self->delete();

            if ( my $item = $self->item ) {
                if ( $item->ingredients->results_exist ) {
                    return $item->delta_to_value_or_recalculate( $self->value => 0, $self->unit_id => undef, $ucg );
                }

                $item->delete();
            }

            return;
        }
    );
}

=head2 set_value_update_item( $value, $ucg? )

Returns the updated C<Result::Item> or an empty list if it doesn't exist.

=cut

sub set_value_update_item ( $self, $new_value, $ucg = undef ) {
    $self->txn_do(
        sub {
            my $old_value = $self->value;
            $self->update( { value => $new_value } );
            $self->item or return;
            $self->item->delta_to_value_or_recalculate(
                $old_value => $new_value,
                ( $self->unit_id ) x 2, $ucg
            );
        }
    );
}

=head2 set_value_unit_update_item( $value, $unit, $ucg? )

Returns the updated C<Result::Item> or an empty list if it doesn't exist.

=cut

sub set_value_unit_update_item ( $self, $new_value, $new_unit_id, $ucg = undef ) {
    $self->txn_do(
        sub {
            my $old_value   = $self->value;
            my $old_unit_id = $self->unit_id;

            $self->update( { value => $new_value, unit_id => $new_unit_id } );
            $self->item or return;
            $self->item->delta_to_value_or_recalculate(
                $old_value   => $new_value,
                $old_unit_id => $new_unit_id,
                $ucg
            );
        }
    );
}

sub for_ingredients_editor ($self) {
    my $unit              = $self->unit;
    my @convertible_units = $self->article->units->search(
        {
            id => { '!=' => $unit->id },
        }
    )->all;

    # transform Result::Unit objects into plain hashes
    for ( $unit, @convertible_units ) {
        my $u = $_;

        $_ = { map { $_ => $u->get_column($_) } qw<id short_name long_name> };
    }

    return {
        id           => $self->id,
        prepare      => $self->prepare,
        position     => $self->position,
        value        => $self->value,
        comment      => $self->comment,
        article      => { name => $self->article->name, comment => $self->article->comment },
        current_unit => $unit,
        units        => \@convertible_units,
    };
}

1;

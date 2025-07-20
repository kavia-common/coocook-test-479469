package Coocook::Schema::Result::Item;

# ABSTRACT: each database row is 1 item of a purchase list and subsumes 1 or more dish ingredients

use Coocook::Base qw(Moose);

use Carp;

extends 'Coocook::Schema::Result';

__PACKAGE__->table('items');

__PACKAGE__->add_columns(
    id               => { data_type => 'integer', is_auto_increment => 1 },
    purchase_list_id => { data_type => 'integer' },
    value            => { data_type => 'real' },
    offset           => { data_type => 'real', default_value => 0 },
    unit_id          => { data_type => 'integer' },
    article_id       => { data_type => 'integer' },
    purchased        => { data_type => 'boolean', default_value => 0 },
    comment          => { data_type => 'text' },
);

__PACKAGE__->set_primary_key('id');

__PACKAGE__->add_unique_constraints( [qw<purchase_list_id article_id unit_id>] );

__PACKAGE__->belongs_to(
    purchase_list => 'Coocook::Schema::Result::PurchaseList',
    'purchase_list_id'
);

__PACKAGE__->belongs_to( article => 'Coocook::Schema::Result::Article', 'article_id' );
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

__PACKAGE__->has_many(
    other_items => __PACKAGE__,
    sub ($args) {
        return {
            "$args->{foreign_alias}.id"               => { '!='   => { -ident => "$args->{self_alias}.id" } },
            "$args->{foreign_alias}.purchase_list_id" => { -ident => "$args->{self_alias}.purchase_list_id" },
        };
    }
);

__PACKAGE__->has_many( ingredients => 'Coocook::Schema::Result::DishIngredient', 'item_id' );

__PACKAGE__->meta->make_immutable;

=encoding utf8

=head2 delta_to_value_or_recalculate( $value1 => $value2, $unit1_id => $unit2_id, $ucg? )

Calculate the difference from C<$value1 $unit1> to C<$value2 $unit2> and
add/subtract the difference to/from the item’s value.
If the item has a positive offset (rounding difference) and the value is increased
or the item has a negative offset and the value is decreased,
the offset is reduced until the difference exceeds the offset.
If values cannot be converted to the item’s unit,
the item’s value is recalculated from its dish ingredients instead.
Does B<not> change any dish ingredients on its own—any modifications to the dish ingredients must be done beforehand.
Returns the C<Item> if it still exists.
In case of recalculation the item might get deleted.

=cut

sub delta_to_value_or_recalculate ( $self, $value1, $value2, $unit1_id, $unit2_id, $ucg = undef ) {
    defined $value1 or croak "Value 1 must be defined";
    defined $value2 or croak "Value 2 must be defined";
    $unit1_id       or $unit2_id or croak "Unit 1 and 2 must not be both undefined";
    ( $value1 == 0 or $unit1_id ) or croak "Unit for value 1 must be defined";
    ( $value2 == 0 or $unit2_id ) or croak "Unit for value 2 must be defined";

    if (   ( $value1 and $unit1_id != $self->unit_id )
        or ( $value2 and $unit2_id != $self->unit_id ) )
    {
        $ucg ||= $self->purchase_list->project->unit_conversion_graph;

        my $factor1 =
          ( $value1 and $unit1_id != $self->unit_id )
          ? $ucg->factor_between_units( $unit1_id => $self->unit_id )
          : 1;

        my $factor2 =
          ( $value2 and $unit2_id != $self->unit_id )
          ? $ucg->factor_between_units( $unit2_id => $self->unit_id )
          : 1;

        if ( !$factor1 or !$factor2 ) {
            my $factor1_2 =
              ( $unit1_id and $unit2_id ) ? $ucg->factor_between_units( $unit1_id => $unit2_id ) : undef;

            if ( $factor1_2 and $value1 * $factor1_2 == $value2 ) {
                return $self;    # value1/2 cannot be convert to item unit but are equal
            }

            # difference cannot be converted to item's unit
            return $self->calculate_value_from_ingredients();
        }

        $value1 *= $factor1;
        $value2 *= $factor2;
    }

    return $self->_delta_to_value_adjust_offset( $value2 - $value1 );
}

=head2 set_value_offset_unit( $value, $offset, $unit_id )

Set value, offset and unit_id of the item. Useful for conversion by 1 click.
Returns the original C<Result::Item> or a different one of the original was merged into that.

=cut

sub set_value_offset_unit ( $self, $value, $offset, $unit_id ) {
    $self->txn_do(
        sub {
            my $existing_item = $self->result_source->resultset->find(
                {
                    purchase_list_id => $self->purchase_list_id,
                    article_id       => $self->article_id,
                    unit_id          => $unit_id,
                }
            );

            if ($existing_item) {
                $existing_item->update(
                    {
                        value  => $existing_item->value + $value,
                        offset => $existing_item->offset + $offset,
                    }
                );

                $self->ingredients->update( { item_id => $existing_item->id } );

                $self->delete;

                return $existing_item;
            }
            else {
                $self->update(
                    {
                        unit_id => $unit_id,
                        value   => $value,
                        offset  => $offset,
                    }
                );

                return $self;
            }
        }
    );
}

=head2 remove_ingredients( $union_conversion_graph, @ingredient_results )

Returns the updated C<Result::Item> or C<undef> if it has been deleted.

=cut

sub remove_ingredients ( $self, $ucg, @ingredients_to_remove ) {
    $self->txn_do(
        sub {
            my $recalculate_value;

            for my $ingredient (@ingredients_to_remove) {
                $ingredient->item_id == $self->id
                  or croak "Can't remove ingredient that doesn't belong to this purchase list item";

                $ingredient->update( { item_id => undef } );

                next if $recalculate_value;

                if ( $ingredient->value == 0 ) {
                    next;    # nothing to do
                }

                # same unit (factor == 1) or convertible unit
                if ( my $factor = $ucg->factor_between_units( $ingredient->unit_id => $self->unit_id ) ) {
                    my $delta = -1 * $ingredient->value * $factor;

                    if ( $self->value + $delta > 0 ) {    # new value < 0 is implausible
                        $self->_delta_to_value_adjust_offset($delta);
                        next;
                    }
                }

                $recalculate_value = 1;
            }

            if ($recalculate_value) {
                return $self->calculate_value_from_ingredients($ucg);
            }
            elsif ( not $self->ingredients->results_exist ) {
                $self->delete();
                return;
            }

            return $self;
        }
    );
}

=head2 total()

Returns total, i.e. sum of the item's value and offset.

=cut

sub total ($self) { return $self->value + $self->offset }

=head2 calculate_value_from_ingredients($ucg?)

Updates this item’s value from its ingredients’ values. Always resets offset to zero.
Might assign ingredients to other existing or new purchase list items if they cannot
be converted to this item’s unit.
Returns the C<Result::Item> itself if it still exists or an empty list
if no ingredients remained assigned to this item and the item has been deleted.

=cut

sub calculate_value_from_ingredients ( $self, $ucg = undef ) {
    $self->txn_do(
        sub {
            my $item_value            = 0;
            my $remaining_ingredients = 0;
            my @dangling_ingredients  = ();

            $ucg ||= $self->purchase_list->project->unit_conversion_graph;

            for my $ingredient ( $self->ingredients->all ) {
                if ( $ingredient->value == 0 ) {
                    $remaining_ingredients++;
                    next;
                }

                if ( my $factor = $ucg->factor_between_units( $ingredient->unit_id => $self->unit_id ) ) {
                    $item_value += $ingredient->value * $factor;
                    $remaining_ingredients++;
                    next;
                }

                $ingredient->update( { item_id => undef } );
                push @dangling_ingredients, $ingredient;
            }

            if (@dangling_ingredients) {
                my @other_items = $self->other_items->all;

                # add dangling ingredients existing/new items with minimal number of new items
              INGREDIENT: for my $ingredient (@dangling_ingredients) {
                    for my $other_item (@other_items) {
                        if ( my $factor = $ucg->factor_between_units( $ingredient->unit_id => $other_item->unit_id ) ) {
                            $ingredient->update( { item_id => $other_item->id } );
                            $other_item->_delta_to_value_adjust_offset( $ingredient->value * $factor );
                            next INGREDIENT;
                        }
                    }

                    my $new_item = $ingredient->assign_to_purchase_list( $self->purchase_list_id, $ucg );
                    push @other_items, $new_item;
                }
            }

            if ($remaining_ingredients) {
                $self->update( { value => $item_value, offset => 0 } );
                return $self;
            }
            else {
                $self->delete();
                return;
            }
        }
    );
}

=head2 _delta_to_value_adjust_offset($delta)

Adds/subtracts <$delta> to/from the item’s value and adjusts the item’s offset.
The delta needs to be given in the item’s unit.
Does B<not> change any dish ingredients.

=cut

sub _delta_to_value_adjust_offset ( $self, $delta ) {
    return $self if $delta == 0;

    my $value = $self->value + $delta;
    $value >= 0 or croak "Delta creates negative value";

    $self->set_column( value => $value );

    my $offset = $self->offset;

    if (   ( $delta < 0 and $offset < 0 )
        or ( $delta > 0 and $offset > 0 ) )    # both are negative or both positive
    {
        if ( abs($delta) <= abs($offset) ) {    # fill up offset if possible
            $offset -= $delta;
            return $self->update( { offset => $offset } );
        }
    }

    $self->update( { offset => 0 } );           # otherwise clear offset
}

1;

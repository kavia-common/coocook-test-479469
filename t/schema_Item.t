use Coocook::Base;
use Test2::V0;

use lib "t/lib";
use TestDB qw(txn_do_and_rollback);

plan( tests => 12 );

my $db = TestDB->new();

# this is a SQL query useful for debugging
# is it only run to assert that it works with the current schema
$db->storage->dbh_do( sub ( $storage, $dbh ) { $dbh->do(<<SQL) } );
SELECT
    items.id AS item_id,
    items.value,
    items.offset,
    (SELECT short_name FROM units WHERE units.id = items.unit_id) unit,
    (SELECT name FROM articles WHERE articles.id = items.article_id) article,
    di.value,
    (SELECT short_name FROM units WHERE units.id = di.unit_id) unit,
    di.id AS ingredient_id
FROM items
JOIN dish_ingredients di ON items.id = di.item_id
ORDER BY items.id
SQL

my $project = $db->resultset('Project')->find(1);
my $items   = $project->purchase_lists->find(1)->items;
my $ucg     = $project->unit_conversion_graph();

my ( $g, $kg, $t, $ml, $l ) =
  map { $project->units->find( { short_name => $_ } ) } qw( g kg t ml l );

subtest delta_to_value_or_recalculate => sub {
    my $item = $items->find(1);    # repeatedly a block variable to avoid caching in Result object

    like dies { $item->delta_to_value_or_recalculate( undef, undef, undef, undef ) } => qr/value 1/i;
    like dies { $item->delta_to_value_or_recalculate( 0,     undef, undef, undef ) } => qr/value 2/i;
    like dies { $item->delta_to_value_or_recalculate( 0, 0, undef, undef ) } => qr/unit 1 and 2/i;
    like dies { $item->delta_to_value_or_recalculate( 1, 1, undef, 1 ) }     => qr/unit for value 1/i;
    like dies { $item->delta_to_value_or_recalculate( 1, 1, 1,     undef ) } => qr/unit for value 2/i;

    # passing test cases without exception are tested in schema_DishIngredient.t
};

{
    my $item = $items->find(1);

    like dies { $item->remove_ingredients() } => qr/arguments/,
      "remove_ingredients() without UnitConversionGraph";

    is $item->remove_ingredients( $ucg, () ) => exact_ref($item),
      "remove_ingredients() without ingredients";
    $item->discard_changes();
    is $item->value => 14.5, "... value unchanged";
}

subtest "remove 1kg", txn_do_and_rollback $db, sub {
    my $item       = $items->find(1);
    my $ingredient = $item->ingredients->find(7);
    is $item->remove_ingredients( $ucg, $ingredient ) => exact_ref($item);
    $item->discard_changes();
    $ingredient->discard_changes();
    is $item->value => 13.5, "value decreased by 1kg";
    is $ingredient->item_id => undef;
};

subtest "remove 500g", txn_do_and_rollback $db, sub {
    my $item       = $items->find(1);
    my $ingredient = $item->ingredients->find(1);
    is $item->remove_ingredients( $ucg, $ingredient ) => exact_ref($item);
    $item->discard_changes();
    $ingredient->discard_changes();
    is $item->value => 14.0, "value decreased by 500g";
    is $ingredient->item_id => undef;
};

subtest "remove g from t", txn_do_and_rollback $db, sub {
    my $item       = $items->find(2);
    my $ingredient = $item->ingredients->find(2);

    $project->unit_conversions->results_exist(
        [
            { unit1_id => $item->unit_id, unit2_id => $t->id },
            { unit1_id => $t->id,         unit2_id => $item->unit_id },
        ]
    ) and die "tests expects no direct conversion from g to t";

    ok $item->update( { value => 1.0, unit_id => $t->id } );
    is $item->remove_ingredients( $ucg, $ingredient ) => exact_ref($item);
    $item->discard_changes();
    $ingredient->discard_changes();
    is $item->value => 0.999_995, "value decreased by 5g";
    is $ingredient->item_id => undef;
};

subtest "recalculation if removing ingredient decreases value to <0", txn_do_and_rollback $db, sub {
    my $item       = $items->find(1);
    my $ingredient = $item->ingredients->find(1);
    $item->update( { value => 42 } );
    $ingredient->update( { unit_id => $t->id } );
    is $item->remove_ingredients( $ucg, $ingredient ) => exact_ref($item);
    $item->discard_changes();
    is $item->value => 14.0, "item value recalculated";
};

my $item = $items->find(1);
$item->update( { value => 42 } );    # manipulate value
my $ingredient = $item->ingredients->create(
    {
        dish_id    => 1,
        prepare    => 0,
        value      => 1,
        unit_id    => $l->id,
        article_id => $item->article_id,
        comment    => '',
    }
);

subtest "remove l from kg (unit without conversion)", txn_do_and_rollback $db, sub {
    is $item->remove_ingredients( $ucg, $ingredient ) => exact_ref($item);
    $item->discard_changes();
    $ingredient->discard_changes();
    is $item->value => 14.5, "item value recalculated";
    is $ingredient->item_id => undef;
};

subtest "calculate_value_from_ingredients", txn_do_and_rollback $db, sub {
    is $item->calculate_value_from_ingredients() => exact_ref($item);
    is $item->ingredients->count                 => 4;
    is $item->value                              => 14.5;

    $ingredient->discard_changes();
    isnt $ingredient->item_id   => $item->id, "new item ID";
    is $ingredient->item->value => 1, "value of 5th ingredient";
    is $ingredient->unit_id     => $l->id, "same unit ID";
};

subtest "calculate_value_from_ingredients", txn_do_and_rollback $db, sub {
    $item->ingredients->find(1)->update( { unit_id => $l->id } );    # set to l to force recalculation
    $item->ingredients->update( { value => 0 } );    # value 0 is valid, item must not be removed
    is $item->calculate_value_from_ingredients() => exact_ref($item);
    $item->discard_changes();
    is $item->value => 0.0, "item value recalculated";
    is $item->ingredients->count => $_, "item still has $_ ingredients" for 5;
};

subtest "remove all ingredients", txn_do_and_rollback $db, sub {
    my @ingredients = $item->ingredients->all;
    is $item->remove_ingredients( $ucg, @ingredients ) => undef;
    $item->discard_changes();
    ok !$item->in_storage, "item was deleted";
    for (@ingredients) {
        $_->discard_changes();
        is $_->item_id => undef;
    }
};

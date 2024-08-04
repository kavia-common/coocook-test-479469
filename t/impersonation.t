use Test2::V0;

use lib 't/lib';
use Test::Coocook;

plan(5);

my $t = Test::Coocook->new();

# setup
$t->get_ok('/login');
$t->login_ok( 'john_doe', 'P@ssw0rd' );

subtest "viewing your own account" => sub {
    my @texts = ( 'disabled', 'This is your own user account' );

    $t->get_ok('/admin/user/john_doe');
    $t->content_contains($_) for @texts;

    $t->get_ok('/admin/user/other');
    $t->content_lacks($_) for @texts;
};

subtest "start and stop impersonation" => sub {
    $t->get_ok('/admin/user/other');

    $t->submit_form_ok( { form_name => 'impersonate' }, 'click "impersonate"' );

    $t->text_contains("John Doe, you are currently impersonating Other User (other)");

    $t->follow_link_ok( { text => 'Profile' } );
    $t->base_like(qr{/user/other$});

    $t->submit_form( form_name => 'stop-impersonation' );
    $t->text_lacks('impersonating');

    $t->follow_link_ok( { text => 'Profile' } );
    $t->base_like(qr{/user/john_doe$});
};

subtest "impersonation fails without 'site_admin' role" => sub {
    $t->get_ok('/admin/user/other');
    $t->schema->resultset('User')->find( { name => 'john_doe' } )->roles_users->delete();
    ok $t->submit_form( form_name => 'impersonate' ), 'click "impersonate"';
    $t->status_is(403);
};

use Test2::V0;

use lib 't/lib';
use Test::Coocook;

plan(7);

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

subtest "logout stops impersonation" => sub {
    $t->get_ok('/admin/user/other');

    $t->submit_form_ok( { form_name => 'impersonate' }, 'click "impersonate"' );
    $t->text_contains("John Doe, you are currently impersonating Other User (other)");

    $t->form_number(2);    # stop-impersonation form is now form 1
    $t->logout_ok();
    $t->content_lacks('impersonating');
    $t->text_contains('John Doe');

    $t->logout_ok();
    $t->content_lacks('impersonating');
    $t->content_lacks('John Doe');

    $t->login_ok( 'john_doe', 'P@ssw0rd' );    # restore previous state
    $t->content_lacks('impersonating');
    $t->text_contains('John Doe');
};

subtest "no 2nd-level impersonation" => sub {
    my @texts = ( 'disabled', 'You are already impersonating' );

    $t->get_ok('/admin/user/other_admin');
    $t->content_lacks($_) for @texts;
    $t->submit_form_ok( { form_name => 'impersonate' }, 'click "impersonate"' );
    $t->text_contains("John Doe, you are currently impersonating Other Admin (other_admin)");

    for my $user (qw( john_doe other other_admin )) {
        $t->get_ok( '/admin/user/' . $user );
        $t->content_contains($_) for @texts;
    }

    $t->submit_form( form_name => 'stop-impersonation' );
};

subtest "impersonation fails without 'site_admin' role" => sub {
    $t->get_ok('/admin/user/other');
    $t->schema->resultset('User')->find( { name => 'john_doe' } )->roles_users->delete();
    ok $t->submit_form( form_name => 'impersonate' ), 'click "impersonate"';
    $t->status_is(403);
};

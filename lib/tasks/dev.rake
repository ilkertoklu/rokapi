namespace :dev do
  desc "Give a local test account a paid plan: EMAIL=who@rokapi.test [PLAN=max]"
  task subscribe: :environment do
    abort "Only in development." unless Rails.env.development?

    user = User.find_by!(email: ENV.fetch("EMAIL"))
    plan = Plan.fetch(ENV.fetch("PLAN", "max"))

    Pay::Purchasekit::Subscription.create! customer: user.payment_processor, name: "default", quantity: 1,
      processor_id: "sub_dev_#{SecureRandom.hex(6)}", processor_plan: plan.store_product_ids.first,
      status: "active", current_period_start: Time.current, current_period_end: 1.year.from_now

    puts "#{user.email}: #{plan.key}, %#{user.reload.usage_left_percentage} left"
  end
end

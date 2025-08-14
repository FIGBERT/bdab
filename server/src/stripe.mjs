import Stripe from "npm:stripe@^18.4.0";

const stripe = new Stripe(Deno.env.get("STRIPE_API_KEY"));

export async function products() {
  const resp = await stripe.products.list({ limit: 100 });
  return resp.data
    .map((x) => {
      let price = () => {
        if (typeof x.default_price === "string") {
          return x.default_price;
        }
        return "";
      };

      return {
        id: x.id,
        description: x.description || "",
        price_id: price(),
        metadata: x.metadata,
      };
    })
    .reverse();
}

export async function checkout(id, success, cancel, error) {
  const session = await stripe.checkout.sessions.create({
    line_items: [{ price: id, quantity: 1 }],
    automatic_tax: { enabled: true },
    mode: "payment",
    success_url: success,
    cancel_url: cancel,
  });
  return session.url || error;
}

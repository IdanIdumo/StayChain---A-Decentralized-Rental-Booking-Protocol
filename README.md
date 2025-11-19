# 🏠 StayChain - Decentralized Rental Booking Protocol

A peer-to-peer rental marketplace built on Stacks blockchain, eliminating intermediaries and empowering hosts and guests with direct, trustless bookings.

## 🌟 Features

- **🏡 On-chain Listings**: Create and manage rental properties with IPFS metadata
- **💰 Escrow System**: Secure payments locked until check-in confirmation
- **⭐ Immutable Reviews**: Transparent rating system tied to wallet addresses
- **🔒 Trustless Bookings**: No intermediaries, direct host-guest transactions
- **💳 Low Fees**: Minimal platform fees (2.5% default, configurable)

## 🔧 Problem Solved

- ❌ High centralized platform fees (15-20%)
- ❌ Platform control over listings and reviews
- ❌ Payment delays and restrictions for hosts
- ❌ Last-minute cancellation risks for guests
- ❌ Censorship and account suspension risks

## 💡 Solution Benefits

- ✅ Lower fees and direct payouts to hosts
- ✅ Global access without geographic restrictions
- ✅ Transparent, manipulation-proof reviews
- ✅ Wallet-based portable reputation system
- ✅ Immutable booking history and terms

## 🚀 Quick Start

### Prerequisites
- [Clarinet](https://docs.hiro.so/stacks/clarinet) installed
- Stacks wallet with testnet STX

### Installation
```bash
git clone <repository-url>
cd StayChain---A-Decentralized-Rental-Booking-Protocol
clarinet check
```

### Testing
```bash
npm install
npm test
```

## 📋 Contract Functions

### 🏠 Listing Management

#### `create-listing`
Create a new rental listing
```clarity
(create-listing "Cozy Apartment" "ipfs://QmHash123" u100)
```
- `title`: Property title (max 100 chars)
- `metadata-uri`: IPFS or web URL with property details
- `price-per-night`: Price in microSTX per night

#### `update-listing-availability`
Toggle listing availability (hosts only)
```clarity
(update-listing-availability u1 false)
```

### 📅 Booking System

#### `book-listing`
Book a property with escrow payment
```clarity
(book-listing u1 u1000 u1003)
```
- `listing-id`: Target property ID
- `check-in`: Check-in block height
- `check-out`: Check-out block height

#### `confirm-checkin`
Release escrowed funds to host (hosts only)
```clarity
(confirm-checkin u1)
```

#### `cancel-booking`
Cancel booking and refund guest (guests only, before check-in)
```clarity
(cancel-booking u1)
```

### ⭐ Review System

#### `leave-review`
Rate and review users after completed stays
```clarity
(leave-review 'SP2C2YFP12AJZB4MABJBAJ55XECVS7E4PMMZ89YZR u5 "Amazing host!")
```
- `reviewed`: Principal of user being reviewed
- `rating`: 1-5 star rating
- `comment`: Review text (max 500 chars)

### 📊 Read-Only Functions

#### Get Information
- `get-listing`: Retrieve listing details
- `get-booking`: Retrieve booking details
- `get-review`: Get review between two users
- `get-user-rating`: Get average user rating
- `get-user-review-count`: Get total reviews for user
- `calculate-booking-cost`: Calculate total cost including fees

## 💼 Business Model

- **Platform Fee**: 2.5% of booking amount (configurable by contract owner)
- **Revenue Sources**: Platform fees from completed bookings
- **Cost Structure**: Minimal operational costs, self-executing contracts

## 🔐 Security Features

- **Escrow Protection**: Funds locked until host confirms check-in
- **Time-based Controls**: Cancellations only allowed before check-in
- **Access Controls**: Function-specific permissions (host/guest/owner)
- **Input Validation**: Price and rating bounds checking
- **Overflow Protection**: Safe arithmetic operations

## 🛣️ Roadmap

- [ ] 🏛️ DAO governance for dispute resolution
- [ ] 🌐 Multi-currency support (different tokens)
- [ ] 📱 Mobile-first web3 interface
- [ ] 🤖 Automated pricing suggestions
- [ ] 🔍 Advanced search and filtering
- [ ] 💬 In-app messaging system

## 🤝 Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open Pull Request

## 📄 License

This project is licensed under the MIT License.

## 🏗️ Architecture

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│      Host       │    │      Guest      │    │   Platform      │
│                 │    │                 │    │                 │
│ • Create listing│    │ • Book property │    │ • Collect fees  │
│ • Confirm visits│    │ • Leave reviews │    │ • Facilitate    │
│ • Receive funds │    │ • Cancel early  │    │ • Govern rules  │
└─────────────────┘    └─────────────────┘    └─────────────────┘
         │                       │                       │
         └───────────────────────┼───────────────────────┘
                                 │
                    ┌─────────────────────┐
                    │   StayChain Smart   │
                    │      Contract       │
                    │                     │
                    │ • Listings Map      │
                    │ • Bookings Map      │
                    │ • Reviews Map       │
                    │ • Escrow System     │
                    │ • Rating System     │
                    └─────────────────────┘
```

## 📞 Support

- 📧 Email: support@staychain.protocol
- 💬 Discord: [StayChain Community](https://discord.gg/staychain)
- 🐦 Twitter: [@StayChainDAO](https://twitter.com/staychaindao)

---

*Built with ❤️ on Stacks blockchain for a decentralized future of travel*

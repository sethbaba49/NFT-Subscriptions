# 🎫 NFT Subscriptions

> Transform your services into NFT-powered subscriptions! 🚀

## 📖 Overview

NFT Subscriptions is a Clarity smart contract that enables service providers to offer monthly or yearly access to their products through NFTs. Each subscription NFT represents active access to a specific service and can be transferred, renewed, or burned.

## ✨ Features

- 🏪 **Service Management**: Create and manage multiple subscription services
- 🎟️ **NFT-Based Access**: Each subscription is represented as a unique NFT
- 📅 **Flexible Duration**: Support for both monthly and yearly subscriptions
- 🔄 **Renewal System**: Easy subscription renewal without losing NFT ownership
- 💸 **STX Payments**: Secure payments using STX tokens
- 🔐 **Access Control**: Verify active subscriptions for service access
- 📊 **Real-time Status**: Check subscription status and remaining time

## 🛠️ Contract Functions

### Service Management
- `create-service` - Create a new subscription service
- `update-service` - Update existing service details
- `get-service` - Retrieve service information

### Subscription Operations
- `mint-monthly-subscription` - Purchase a monthly subscription NFT
- `mint-yearly-subscription` - Purchase a yearly subscription NFT
- `renew-monthly-subscription` - Renew subscription for one month
- `renew-yearly-subscription` - Renew subscription for one year

### Access Control
- `is-subscription-active` - Check if subscription is currently active
- `can-access-service` - Verify access rights for specific service
- `get-subscription-remaining-blocks` - Get remaining subscription time

### NFT Operations
- `transfer` - Transfer subscription NFT to another user
- `burn` - Permanently destroy subscription NFT
- `get-owner` - Get current NFT owner

## 🚀 Getting Started

### Prerequisites
- Clarinet installed
- STX wallet with sufficient balance

### Deployment

```bash
clarinet deploy
```

### Usage Examples

#### Create a Service
```bash
clarinet console
```

```clarity
(contract-call? .nft-subscriptions create-service "Premium Music" u1000000 u10000000)
```

#### Purchase Monthly Subscription
```clarity
(contract-call? .nft-subscriptions mint-monthly-subscription u1)
```

#### Check Subscription Status
```clarity
(contract-call? .nft-subscriptions is-subscription-active u1)
```

#### Verify Service Access
```clarity
(contract-call? .nft-subscriptions can-access-service u1 u1)
```

## 💰 Pricing Structure

- Monthly subscriptions: ~30 days (4,320 blocks)
- Yearly subscriptions: ~365 days (52,560 blocks)
- Prices set per service by contract owner
- Payments made in STX tokens

## 🔧 Configuration

Block duration assumptions:
- 1 block ≈ 10 minutes
- 1 month ≈ 4,320 blocks
- 1 year ≈ 52,560 blocks

## 📝 Error Codes

- `u100` - Owner only operation
- `u101` - Not token owner
- `u102` - Subscription expired
- `u103` - Invalid duration
- `u104` - Token not found
- `u105` - Insufficient payment
- `u106` - Service not found
- `u107` - Service already exists

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

## 📄 License

This project is open source and available under the MIT License.

## 🎯 Use Cases

- 🎵 Music streaming services
- 📺 Video platforms
- 📰 News subscriptions
- 🎮 Gaming access
- 💼 SaaS products
- 🏋️ Fitness apps
- 📚 Educational content

---

Built with ❤️ using Clarity and Stacks blockchain
```

**Git Commit Message:**
```
feat: implement NFT subscription system with monthly/yearly access control
```

**GitHub Pull Request Title:**
```
🎫 Add NFT Subscriptions MVP - Service access through transferable NFTs
```

**GitHub Pull Request Description:**
```
## 🎯 Summary
Implements a complete NFT subscription system allowing service providers to offer monthly/yearly access through transferable NFTs.

## ✅ What's Added
- **Service Management**: Create and update subscription services with flexible pricing
- **NFT Minting**: Mint subscription NFTs for monthly or yearly access
- **Access Control**: Verify active subscriptions and service access rights
- **Renewal System**: Extend subscriptions without losing NFT ownership
- **Transfer Support**: Full NFT transfer functionality between users
- **Payment Integration**: STX-based payment system for subscriptions

## 🔧 Technical Details
- 150+ lines of clean Clarity code
- Comprehensive error handling with descriptive error codes
- Block-based time tracking for subscription duration
- Efficient data structures using maps
